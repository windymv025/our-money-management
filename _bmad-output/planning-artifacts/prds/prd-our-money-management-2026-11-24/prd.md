---
title: OurMoney
status: final
created: 2026-11-24
updated: 2026-11-25
---

# PRD: OurMoney — Sổ chi tiêu chung cho gia đình
*Tên tạm — chờ chốt (xem Câu hỏi mở Q1).*

## 0. Mục đích tài liệu

PRD này dành cho chủ sản phẩm (anh Vương) và các bước tiếp theo: UX (`bmad-ux`), kiến trúc (`bmad-architecture`), chia epic/story (`bmad-create-epics-and-stories`). Tài liệu mô tả **sản phẩm làm gì và cho ai**. Lựa chọn công nghệ, mô hình dữ liệu và chiến lược đổi backend nằm ở [addendum.md](addendum.md), lấy từ [docs/tong-quan-ky-thuat.md](../../../../docs/tong-quan-ky-thuat.md).

Cách đọc:
- Thuật ngữ ở §3 được dùng đúng nguyên văn trong toàn bộ tài liệu.
- Tính năng nằm ở §4; yêu cầu chức năng được đánh số toàn cục từ FR-1 tới FR-49. Mã `F01…F27` trong ngoặc là mã gốc trong tài liệu kỹ thuật. FR-47, FR-48, FR-49 được thêm sau nên nằm trong nhóm tính năng liên quan (§4.2, §4.15, §4.9), không theo thứ tự số.
- FR không ghi giai đoạn thuộc P1. FR ghi `— P2` hoặc `— P3` ra mắt ở giai đoạn đó. Ý nào trong một FR chỉ áp dụng từ giai đoạn sau thì được ghi tại chỗ, ví dụ "(áp dụng từ P3)". Danh sách đầy đủ theo giai đoạn ở §9.
- Chỗ suy ra mà chưa được xác nhận gắn `[ASSUMPTION]` và được liệt kê lại ở §13. Chỗ chủ sản phẩm cố ý đổi so với tài liệu kỹ thuật được ghi tại chỗ (ví dụ FR-11, §4.13).
- Đầu vào: tài liệu kỹ thuật tổng quan (24/11/2026), bản trích xuất [extract-tong-quan-ky-thuat.md](extract-tong-quan-ky-thuat.md), nghiên cứu thị trường [research-landscape.md](research-landscape.md).

## 1. Tầm nhìn

OurMoney là **một cuốn sổ chi tiêu chung cho cả hộ gia đình**. Vợ chồng — và sau này là con — cùng ghi vào một sổ, thấy cùng một con số trên mọi thiết bị trong vài giây, kể cả khi vừa ghi lúc mất mạng. Mỗi người có vai trò rõ ràng: người quản lý, người ghi, người chỉ xem.

Gia đình Việt hiện tiêu tiền qua nhiều ngân hàng, MoMo, ZaloPay và tiền mặt, nhưng mỗi người ghi trên một app riêng, trên máy riêng. Khoản chi chung phải ghi hai lần, chuyển khoản giữa các ví bị đếm trùng, cuối tháng không ai chắc con số nào đúng. OurMoney giải quyết đúng điểm đó: một sổ duy nhất, chuyển khoản nội bộ là một bản ghi, đối chiếu thoải mái trên màn hình máy tính.

Ghi chép phải nhẹ như nhắn tin. Ngoài form nhập nhanh, OurMoney có **Trợ lý AI**: người dùng nhắn "vừa ăn sáng hết 20k" hoặc chụp hoá đơn, Trợ lý AI hiểu và đề xuất Giao dịch đã điền sẵn Danh mục, người dùng chỉ cần xác nhận.

Sản phẩm bắt đầu từ nhu cầu của chính gia đình tác giả (bỏ hẳn Money Manager của Realbyte). Sau đó sản phẩm mở beta và thương mại hoá theo mô hình miễn phí có quảng cáo vừa phải, cùng các **Gói trả phí** (Premium, AI Ultra Plus) áp cho cả Hộ — một người mua, cả nhà dùng. Điểm khác biệt cạnh tranh là **sổ chung có phân quyền và đồng bộ tức thì**, không phải tự động nhập Giao dịch. Đối thủ (Money Lover, MISA) đã có tính năng đọc thông báo ngân hàng, nên OurMoney đẩy tính năng đó xuống backlog.

### 1.1 Nguyên tắc sản phẩm

Các nguyên tắc dưới đây (lấy từ tài liệu kỹ thuật, mục 1, 2 và 15) là tiêu chí khi phải cắt phạm vi hoặc chọn giữa hai cách làm:

1. **Ra mắt nhanh để thử thị trường.** Khi phải chọn, ưu tiên đưa một giai đoạn ra sớm hơn là làm đủ tính năng. Tính năng không cần cho cổng của giai đoạn (§9) thì lùi sang giai đoạn sau.
2. **Chi phí vận hành gần như bằng 0** ở giai đoạn đầu (NFR-4). Tính năng làm chi phí tăng theo số người dùng phải có nguồn bù (Gói trả phí hoặc quảng cáo).
3. **Không bao giờ đánh mất khả năng đổi backend** (NFR-7), kể cả để ra mắt nhanh hơn.
4. **Đồng bộ là giá trị cốt lõi và luôn miễn phí.** Money Manager thu phí đồng bộ mà vẫn bị chê. Ở OurMoney, sổ chung đồng bộ tức thì giữa các Thành viên có ở mọi Gói. Gói chỉ giới hạn số người, số Quỹ chung, dung lượng ảnh, Lượt AI và quảng cáo (§5), không bao giờ giới hạn đồng bộ.
5. **Đơn giản.** Ghi chép nhẹ như nhắn tin; tính năng làm luồng ghi dài hơn phải chứng minh được giá trị. Người dùng không phải tự lo sao lưu (NFR-9, FR-49).

## 2. Người dùng mục tiêu

**Người dùng chính:** gia đình trẻ ở Việt Nam có từ 2 người cùng chi tiêu, dùng nhiều tài khoản ngân hàng và ví điện tử, muốn biết tiền chung đi đâu. Người dùng đầu tiên là gia đình tác giả. Giao diện có tiếng Việt và tiếng Anh, nên cũng phục vụ gia đình có thành viên người nước ngoài. `[ASSUMPTION: phân khúc thương mại hoá như trên; Tiền chính mặc định VND]`

### 2.1 Việc cần làm (Jobs To Be Done)

- **Chức năng:** ghi một khoản chi trong vài giây, ở bất kỳ đâu, kể cả không có mạng; biết số dư thật của từng tài khoản và từng quỹ.
- **Chức năng:** ghi một khoản bằng một câu nhắn tự nhiên hoặc một tấm ảnh hoá đơn, không phải chọn từng trường.
- **Chức năng:** chuyển tiền giữa ngân hàng và ví mà không làm sai tổng thu chi.
- **Chức năng:** cuối kỳ ngồi máy tính đối chiếu với sao kê ngân hàng, xem tiền đi đâu theo danh mục và theo quỹ.
- **Xã hội / gia đình:** vợ chồng cùng nhìn một con số, không phải hỏi nhau "khoản này anh ghi chưa?"; cho con xem để học quản lý tiền mà không sợ con sửa sổ.
- **Cảm xúc:** yên tâm rằng sổ đúng; không bị quảng cáo làm phiền lúc đang ghi.
- **Chuyển đổi:** bỏ app cũ mà không mất lịch sử giao dịch nhiều năm.

### 2.2 Không phải người dùng (v1)

- Doanh nghiệp, hộ kinh doanh, kế toán chuyên nghiệp.
- Người cần đầu tư, chứng khoán, tiền số.
- Người dùng ngoài Việt Nam, hoặc cần ngôn ngữ ngoài tiếng Việt và tiếng Anh. `[ASSUMPTION]`
- Người chỉ cần app tự động nhập giao dịch từ ngân hàng — tính năng này nằm ở backlog (§9.4).

### 2.3 Hành trình người dùng chính

*Nhân vật minh hoạ: Minh (Chủ hộ, dùng Android và laptop), Lan (vợ, Người ghi, dùng iPhone — ở P1–P2 ghi sổ qua bản web trên trình duyệt điện thoại, FR-21), Bin (con 12 tuổi, Người xem).* `[ASSUMPTION: tên và hoàn cảnh là minh hoạ, dựng từ tài liệu kỹ thuật — anh nên thay bằng tình huống thật của gia đình]` *Mỗi hành trình chỉ ghi những trường có nội dung.*

- **UJ-1. Minh chuyển cả nhà từ Money Manager sang trong một buổi tối.**
  - **Bối cảnh:** Minh đã ghi Money Manager 3 năm trên máy mình; Lan ghi riêng trên máy Lan. Hai sổ không khớp.
  - **Điểm vào:** cài app Android, chưa có tài khoản đăng nhập.
  - **Diễn biến:** đăng nhập bằng Google → đồng ý xử lý dữ liệu → tạo Hộ "Nhà Minh" → chọn ngày bắt đầu Kỳ là ngày 5 (ngày nhận lương) → nhập file Excel xuất từ Money Manager, xem trước, thấy 3 dòng lỗi được chỉ rõ, sửa ánh xạ Danh mục rồi xác nhận → gửi link mời qua Zalo cho Lan với Vai trò Người ghi.
  - **Cao trào:** Lan bấm link trên iPhone, bản web mở ra, Lan đăng nhập và thấy ngay đúng Số dư các Tài khoản tiền mà Minh vừa nhập.
  - **Kết thúc:** Lan ghim bản web lên màn hình chính iPhone; cả hai dùng chung một sổ từ hôm sau.
  - **Ngoại lệ:** file xuất có Danh mục không khớp Danh mục mặc định → app đề xuất tạo Danh mục mới hoặc gộp vào Danh mục có sẵn trước khi ghi.

- **UJ-2. Lan ghi tiền đi chợ dưới hầm siêu thị không có sóng.**
  - **Bối cảnh:** Lan vừa thanh toán bằng MoMo, đang xuống hầm lấy xe, mất mạng.
  - **Điểm vào:** mở OurMoney đã ghim trên màn hình chính iPhone (bản web), nhập PIN.
  - **Diễn biến:** chạm Mẫu giao dịch "Đi chợ" (đã điền sẵn Danh mục, Tài khoản tiền MoMo, Quỹ "Chi tiêu nhà") → gõ `350+42` trong ô số tiền, ô tự cộng → lưu.
  - **Cao trào:** Giao dịch hiện ngay trong sổ với dấu "chờ đồng bộ"; khi Lan lên khỏi hầm, dấu biến mất và Minh nhận được Giao dịch trên máy mình.
  - **Kết thúc:** Số dư MoMo và Quỹ "Chi tiêu nhà" cập nhật trên mọi thiết bị.
  - **Ngoại lệ:** Minh và Lan cùng sửa Giao dịch này lúc cả hai mất mạng → khi đồng bộ, bản sửa muộn hơn được giữ theo quy tắc của FR-15, Lịch sử sửa hiện cả hai phiên bản để Lan kiểm tra.

- **UJ-3. Minh đối chiếu cuối kỳ trên laptop.**
  - **Bối cảnh:** ngày 4, trước khi sang Kỳ mới; Minh mở sao kê Techcombank trên một tab, OurMoney bản web trên tab khác.
  - **Diễn biến:** lọc Giao dịch theo Tài khoản tiền Techcombank trong Kỳ → so từng dòng với sao kê → phát hiện thiếu khoản chuyển 2 triệu sang MoMo → ghi một Chuyển khoản nội bộ Techcombank → MoMo → xem báo cáo theo Danh mục và theo Quỹ (từ P2: so Ngân sách với thực chi, FR-26).
  - **Cao trào:** Số dư Techcombank và MoMo trong app khớp với ngân hàng và ví; tổng chi không bị đếm trùng khoản chuyển.
  - **Kết thúc:** Minh xuất CSV lưu trữ; Kỳ mới tự bắt đầu từ ngày 5.

- **UJ-4. Bin vào xem sổ miễn phí, bà ngoại cần ghi thì nhà mua Premium.** *(Diễn ra từ P3, khi giới hạn Gói được bật.)*
  - **Bối cảnh:** Hộ dùng Gói Miễn phí; Minh (Chủ hộ) và Lan (Người ghi) đã dùng hết 2 chỗ Thành viên được ghi. Minh muốn Bin xem chi tiêu để học quản lý tiền. Vài tháng sau, bà ngoại sang ở cùng và hay đi chợ giúp.
  - **Diễn biến:**
    - *Bin:* Minh mời Bin với Vai trò Người xem, đánh dấu Bin là Thành viên trẻ em và xác nhận đồng ý với tư cách cha mẹ (FR-47) → Bin vào ngay, không cần trả tiền (chỗ Người xem duy nhất của Gói Miễn phí) → Bin thấy sổ chung nhưng không thấy chi tiết Quỹ riêng của bố mẹ, không có nút ghi và không thấy quảng cáo.
    - *Bà ngoại:* Khi Minh mời bà ngoại, app báo Hộ đã đủ 3 Thành viên của Gói Miễn phí (2 Thành viên được ghi + 1 Người xem) và giới thiệu Gói trả phí (Premium: bỏ quảng cáo, không giới hạn Thành viên và Vai trò, không giới hạn Quỹ chung, 50 Lượt AI/ngày) → Minh mua Premium gói năm qua Google Play, áp cho Hộ "Nhà Minh" → mời bà ngoại với Vai trò Người ghi.
  - **Cao trào:** quảng cáo biến mất trên máy Minh và cả máy Lan; bà ngoại vào Hộ và ghi được khoản đi chợ đầu tiên.
  - **Kết thúc:** Gói đang áp, người mua (Minh) và ngày hết hạn hiển thị trong phần cài đặt Hộ, ai trong nhà cũng thấy.
  - **Ngoại lệ:** Premium hết hạn mà không gia hạn → Hộ về Gói Miễn phí theo FR-34: không ai bị xoá; Minh chọn 1 Người ghi giữ quyền ghi, người còn lại thành Người ghi tạm khoá; quảng cáo quay lại.

- **UJ-5. Lan không quên tiền học của Bin.**
  - **Bối cảnh:** học phí 3 triệu đóng ngày 10 hằng tháng.
  - **Diễn biến:** Lan tạo Giao dịch định kỳ "Học phí Bin" hằng tháng ngày 10 → ngày 9 nhận thông báo nhắc (từ P2, FR-28) → tháng 6 trường cho nghỉ hè, Lan bỏ qua riêng lần tháng 6 mà không sửa cả chuỗi.
  - **Cao trào:** báo cáo tháng 6 không có học phí; tháng 7 tự xuất hiện trở lại.

- **UJ-6. Lan ghi bằng một câu nhắn và một tấm ảnh.** *(Diễn ra từ P3, sau UJ-4: Hộ đã có Premium.)*
  - **Bối cảnh:** sáng thứ Hai, Lan vừa mua bánh mì trước cổng công ty, tay còn cầm cốc cà phê, không muốn mở form.
  - **Diễn biến:** mở app → chạm Trợ lý AI → gõ "vừa mua đồ ăn sáng hết 20k" → Trợ lý AI trả về Giao dịch đề xuất: Chi 20.000đ, Danh mục "Ăn uống › Ăn sáng", Tài khoản tiền "Tiền mặt", Quỹ "Chi tiêu nhà", hôm nay 7:40 → Lan chạm Xác nhận. Tối đó đi siêu thị về, Lan chụp hoá đơn dài 12 món → Trợ lý AI đề xuất một Giao dịch 1.284.000đ tách thành 3 Dòng tách (Thực phẩm, Đồ gia dụng, Đồ dùng cho Bin) → Lan đổi Tài khoản tiền sang MoMo rồi xác nhận.
  - **Cao trào:** hai Giao dịch nằm trong sổ, ảnh hoá đơn đính kèm sẵn; Minh thấy ngay trên máy mình.
  - **Kết thúc:** dòng nhỏ dưới ô nhắn báo "Hộ còn 47/50 lượt hôm nay".
  - **Ngoại lệ:** hết lượt trong ngày → Trợ lý AI báo hết lượt, mở sẵn form ghi tay, và giới thiệu Gói cao hơn. Mất mạng → Trợ lý AI báo cần mạng và mở form ghi tay.

## 3. Thuật ngữ

- **Người dùng** — một người có tài khoản đăng nhập OurMoney. Có thể thuộc nhiều Hộ. `[ASSUMPTION]`
- **Hộ** — một sổ chung khép kín. Mọi dữ liệu tài chính thuộc về đúng một Hộ. Một Hộ có 1 Chủ hộ và tại mỗi thời điểm ở một Gói: Gói Miễn phí, hoặc Gói trả phí do một Thành viên áp cho Hộ.
- **Thành viên** — Người dùng thuộc một Hộ, mang đúng một Vai trò trong Hộ đó.
- **Vai trò** — quyền của Thành viên trong Hộ, một trong ba:
  - **Chủ hộ** (owner) — toàn quyền: quản lý Tài khoản tiền, Quỹ chung, Danh mục, Thành viên; mua Gói trả phí.
  - **Người ghi** (editor) — đọc và ghi Giao dịch, tạo Quỹ riêng của mình, mua Gói trả phí; không quản lý Tài khoản tiền, Quỹ chung, Danh mục hay Thành viên.
  - **Người xem** (viewer) — chỉ đọc.
- **Người ghi tạm khoá** — Người ghi vẫn giữ Vai trò Người ghi nhưng tạm chỉ được đọc, vì Hộ đã về Gói Miễn phí và có nhiều Người ghi hơn giới hạn (FR-34). Không chiếm chỗ Người xem. Có lại quyền ghi khi Hộ có Gói trả phí trở lại hoặc khi Chủ hộ chọn người đó giữ quyền ghi.
- **Thành viên được ghi** — Chủ hộ và các Người ghi đang có quyền ghi (không gồm Người ghi tạm khoá).
- **Thành viên trẻ em** — Thành viên được Chủ hộ đánh dấu là dưới 16 tuổi (FR-47). `[ASSUMPTION: ngưỡng tuổi — Q12]`
- **Người tạo** — Thành viên đã tạo một Giao dịch (Chủ hộ hoặc Người ghi). Khác với Vai trò Người ghi.
- **Lời mời** — link hoặc mã để một người tham gia Hộ với Vai trò định sẵn; có hạn dùng.
- **Tài khoản tiền** — nơi tiền thật nằm: tiền mặt, tài khoản ngân hàng, ví điện tử, thẻ tín dụng, khoản vay, khoản tiết kiệm, khoản cho mượn/đi mượn. Có số dư ban đầu. *Khác với tài khoản đăng nhập của Người dùng.*
- **Số dư** — số dư ban đầu cộng mọi Giao dịch liên quan; luôn được tính, không nhập tay.
- **Quỹ** — nhãn phân bổ tiền theo mục đích, độc lập với Tài khoản tiền (ví dụ "Chi tiêu nhà", "Du lịch"). Có hai loại:
  - **Quỹ chung** — của cả Hộ; Chủ hộ quản lý.
  - **Quỹ riêng** — của một Thành viên (chủ Quỹ). Thành viên khác, kể cả Chủ hộ, chỉ thấy là "Quỹ riêng", không có tên (FR-13).
  `[ASSUMPTION: Quỹ là phân bổ ảo, không gắn với Tài khoản tiền]`
- **Danh mục** — phân loại Thu hoặc Chi, có thể có danh mục con.
- **Giao dịch** — một bản ghi tiền vào/ra, gồm ba loại:
  - **Thu**, **Chi** — gắn một Tài khoản tiền, một Danh mục, tuỳ chọn một Quỹ.
  - **Chuyển khoản nội bộ** — một bản ghi duy nhất từ Tài khoản tiền này sang Tài khoản tiền khác trong cùng Hộ; không tính là Thu hay Chi.
- **Giao dịch điều chỉnh** — Giao dịch hệ thống tạo khi Chủ hộ nhập số dư thực tế của một Tài khoản tiền (FR-8).
- **Dòng tách** — một phần của Giao dịch đã tách, có Danh mục/Quỹ riêng; tổng các Dòng tách bằng số tiền Giao dịch.
- **Giao dịch định kỳ** — quy tắc lặp sinh ra Giao dịch theo ngày/tuần/tháng/năm.
- **Mẫu giao dịch** — Giao dịch điền sẵn để ghi nhanh.
- **Tag** — nhãn tự do gắn vào Giao dịch để tìm và lọc (FR-14, FR-25).
- **Kỳ** — khoảng thời gian báo cáo của Hộ, bắt đầu từ ngày do Hộ chọn (mặc định ngày 1).
- **Ngân sách** — hạn mức chi theo Danh mục trong một Kỳ (FR-26).
- **Ngân sách nâng cao** — phần mở rộng của Ngân sách (FR-27): chuyển phần dư hoặc phần vượt sang Kỳ sau, Ngân sách theo Quỹ, so sánh Ngân sách qua nhiều Kỳ. `[ASSUMPTION: nội dung — Q4]`
- **Lịch sử sửa** — các phiên bản trước của một Giao dịch, kèm ai sửa, khi nào.
- **Gói** — mức dịch vụ đang áp cho một Hộ: **Miễn phí**, **Premium** hoặc **AI Ultra Plus**. AI Ultra Plus gồm mọi quyền lợi của Premium. `[ASSUMPTION]`
- **Gói trả phí** — Premium hoặc AI Ultra Plus. Một Thành viên mua Gói trả phí (**người mua Gói**) và áp cho một Hộ mình chọn; mọi Thành viên của Hộ đó dùng chung quyền lợi. Gói đi theo người mua (FR-33, FR-34).
- **Hộ beta** — Hộ được tạo trong P1–P2, trước khi bật giới hạn Gói (§9.3).
- **Hộ hoạt động** — định nghĩa ở §10.
- **Chủ sản phẩm** — người sở hữu và vận hành OurMoney (anh Vương). Khác với Chủ hộ.
- **Trợ lý AI** — khung trò chuyện trong app nhận tin nhắn hoặc ảnh hoá đơn và trả về Giao dịch đề xuất.
- **Giao dịch đề xuất** — Giao dịch do Trợ lý AI điền sẵn, **chưa nằm trong sổ** cho đến khi một Thành viên xác nhận.
- **Lượt AI** — một tin nhắn hoặc một ảnh Người dùng gửi cho Trợ lý AI; cái gì tính và không tính ở FR-40. Hạn mức Lượt AI tính theo Hộ, theo ngày.
- **Tiền chính của Hộ** — đơn vị tiền tệ dùng để quy đổi báo cáo; mặc định VND.
- **Ngôn ngữ giao diện** — ngôn ngữ app hiển thị cho một Người dùng (tiếng Việt hoặc tiếng Anh). Thuộc về Người dùng, không thuộc về Hộ.

## 4. Tính năng

### 4.1 Đăng nhập và khoá app

**Mô tả:** Người dùng đăng nhập bằng Google hoặc email; trên app iOS có thêm Sign in with Apple. Lần đầu đăng nhập phải đồng ý xử lý dữ liệu (§7). App có thể khoá bằng PIN hoặc sinh trắc học vì dữ liệu tài chính nằm trên máy dùng chung trong nhà. Realizes UJ-1, UJ-2.

#### FR-1: Đăng nhập (F01)
Người dùng có thể đăng nhập bằng Google hoặc email/mật khẩu; trên app iOS (từ P3) thêm Sign in with Apple.
- Một Người dùng đăng nhập trên nhiều thiết bị cùng lúc thấy cùng dữ liệu.
- Đăng xuất xoá dữ liệu Hộ đã lưu trên thiết bị đó. Nếu còn Giao dịch chưa đồng bộ, app cảnh báo, nói rõ số Giao dịch chưa đồng bộ, và cho chọn: đồng bộ xong rồi đăng xuất, hoặc huỷ đăng xuất. App không bao giờ âm thầm xoá thay đổi chưa đồng bộ.

#### FR-2: Khoá app (F18)
Người dùng có thể bật khoá app bằng PIN hoặc vân tay/Face ID, và chọn sau bao lâu không dùng thì app hỏi lại.
- Khi khoá đang bật, nội dung tài chính không hiện ở màn hình đa nhiệm của hệ điều hành.
- Quên PIN thì đăng nhập lại để đặt PIN mới; dữ liệu trên máy, kể cả Giao dịch chưa đồng bộ, được giữ nguyên.

### 4.2 Hộ và Thành viên

**Mô tả:** Mọi dữ liệu thuộc về một Hộ. Chủ hộ mời người khác qua Lời mời và gán Vai trò. Từ P3, Gói Miễn phí cho **tối đa 3 Thành viên: 2 Thành viên được ghi (Chủ hộ + 1 Người ghi) và 1 Người xem**; không có Thành viên thứ 4. Gói trả phí bỏ giới hạn số Thành viên và Vai trò. Realizes UJ-1, UJ-4.

#### FR-3: Tạo Hộ (F02)
Người dùng có thể tạo Hộ, trở thành Chủ hộ, chọn ngày bắt đầu Kỳ và Tiền chính của Hộ (P1–P2 cố định VND, FR-11).
- Hộ mới có sẵn bộ Danh mục mặc định theo ngôn ngữ của người tạo Hộ (FR-12, FR-44).
- Người dùng thuộc nhiều Hộ có thể chuyển qua lại giữa các Hộ; mỗi lúc chỉ xem một Hộ. `[ASSUMPTION]`

#### FR-4: Mời Thành viên (F02)
Chủ hộ có thể tạo Lời mời (link hoặc mã) với Vai trò định sẵn và gửi qua bất kỳ kênh nào.
- Lời mời hết hạn sau 7 ngày hoặc khi đã dùng; Chủ hộ thu hồi được Lời mời chưa dùng. `[ASSUMPTION]`
- (Áp dụng từ P3) Ở Gói Miễn phí, Hộ có tối đa 1 Người ghi đang có quyền ghi (ngoài Chủ hộ) và tối đa 1 Người xem — tổng 3 chỗ; Lời mời đang chờ chiếm chỗ của Vai trò đó cho đến khi hết hạn hoặc bị thu hồi. Tạo Lời mời cho Vai trò đã đủ chỗ bị chặn và app giới thiệu Gói trả phí (FR-33).
- (Áp dụng từ P3) Hộ đang có Người ghi tạm khoá hoặc đang vượt giới hạn Gói Miễn phí không tạo được Lời mời mới (FR-34).
- Ở Gói trả phí, số Thành viên và Vai trò không giới hạn.
- (Áp dụng từ P2) Khi tạo Lời mời, Chủ hộ đánh dấu được người được mời là Thành viên trẻ em (FR-47).

#### FR-5: Phân quyền theo Vai trò (F02)
Hệ thống áp quyền theo bảng sau, ở cả giao diện lẫn phía máy chủ:

| Vai trò | Đọc sổ | Ghi Giao dịch | Quản lý Tài khoản tiền, Quỹ chung, Danh mục | Tạo, sửa Quỹ riêng của mình | Mời, xoá Thành viên | Mua Gói trả phí |
| --- | --- | --- | --- | --- | --- | --- |
| Chủ hộ | Có | Có | Có | Có | Có | Có |
| Người ghi | Có | Có | Không | Có | Không | Có |
| Người ghi tạm khoá | Có | Không | Không | Không | Không | Có |
| Người xem | Có | Không | Không | Không | Không | Không |

- Thao tác vượt quyền bị từ chối ở máy chủ kể cả khi giao diện bị can thiệp.
- Người ngoài Hộ không đọc được bất kỳ dữ liệu nào của Hộ.
- "Đọc sổ" tuân theo quy tắc riêng tư của Quỹ riêng (FR-13), cũng được thực thi ở máy chủ.
- `[ASSUMPTION: Người ghi được tạo/sửa Danh mục? — mặc định Không, theo bảng]`
- `[ASSUMPTION: Người ghi tạm khoá vẫn mua được Gói trả phí; mua xong thì Hộ có Gói và người đó có lại quyền ghi]`

#### FR-6: Quản lý vòng đời Thành viên
Chủ hộ có thể đổi Vai trò, xoá Thành viên, và chuyển quyền Chủ hộ cho Thành viên khác; Thành viên có thể tự rời Hộ.
- (Áp dụng từ P3) Đổi một Người xem thành Người ghi tuân theo cùng giới hạn Gói như FR-4.
- Chủ hộ phải chuyển quyền trước khi rời Hộ; nếu Hộ chỉ còn 1 người, rời Hộ đồng nghĩa với xoá Hộ (FR-31).
- Người mua Gói trả phí đang áp cho Hộ rời Hộ hoặc bị xoá khỏi Hộ → Hộ mất Gói ngay (FR-33, FR-34). App báo trước điều này cho người mua khi họ rời Hộ, và cho Chủ hộ khi xoá Thành viên là người mua Gói.
- Giao dịch do Thành viên đã rời/bị xoá tạo vẫn giữ nguyên và vẫn hiện tên Người tạo. `[ASSUMPTION]`
- Quỹ riêng của Thành viên rời Hộ được lưu trữ ẩn danh, không chuyển cho ai:
  - Không ai, kể cả Chủ hộ, xem được tên, Số dư hay danh sách Giao dịch của Quỹ đó.
  - Không gắn được Giao dịch mới vào Quỹ đó, và không ai bỏ lưu trữ được.
  - Giao dịch đã gắn vẫn ở lại sổ và vẫn tính vào Số dư Tài khoản tiền; trường Quỹ hiện "Quỹ riêng" như mọi Quỹ riêng người xem không được xem chi tiết (FR-13).

#### FR-47: Thành viên trẻ em — P2
Chủ hộ có thể đánh dấu một Thành viên (khi tạo Lời mời, hoặc sau đó trong cài đặt Hộ) là Thành viên trẻ em. Chỉ Chủ hộ sửa được dấu này. `[ASSUMPTION: cách đánh dấu; ngưỡng dưới 16 tuổi — Q12]` Realizes UJ-4.
- Lời mời cho Thành viên trẻ em chỉ dùng được sau khi Chủ hộ xác nhận một trong hai: mình là cha mẹ/người giám hộ, hoặc đã có sự đồng ý của cha mẹ/người giám hộ. Bằng chứng đồng ý được lưu (ai, lúc nào, phiên bản điều khoản) (CR-8).
- Khi lên P2, Chủ hộ của Hộ tạo ở P1 được nhắc rà soát và đánh dấu Thành viên trẻ em đã có trong Hộ.
- Thành viên trẻ em không bao giờ thấy quảng cáo (FR-35, từ P3), không dùng Trợ lý AI, và không nhận được quyền Chủ hộ. `[ASSUMPTION]`

### 4.3 Tài khoản tiền

**Mô tả:** Chủ hộ khai báo nơi tiền thật nằm. Số dư luôn tính từ Giao dịch. Realizes UJ-1, UJ-3.

#### FR-7: Quản lý Tài khoản tiền (F03)
Chủ hộ có thể tạo, sửa, ẩn Tài khoản tiền loại tiền mặt, ngân hàng, ví điện tử, thẻ tín dụng, với số dư ban đầu.
- Số dư mỗi Tài khoản tiền = số dư ban đầu + Thu − Chi ± Chuyển khoản nội bộ.
- Ẩn Tài khoản tiền không xoá Giao dịch của nó; báo cáo lịch sử vẫn đúng.

#### FR-8: Điều chỉnh số dư
Chủ hộ có thể nhập số dư thực tế của một Tài khoản tiền; hệ thống tạo một Giao dịch điều chỉnh bằng chênh lệch. `[ASSUMPTION: cần cho đối chiếu UJ-3; tương đương tính năng của Money Manager]`
- Giao dịch điều chỉnh được đánh dấu riêng và có thể loại khỏi báo cáo Thu/Chi.

#### FR-9: Thẻ tín dụng (F22) — P2
Chủ hộ có thể khai báo ngày sao kê, hạn thanh toán cho thẻ tín dụng và theo dõi kế hoạch trả góp.
- App hiện dư nợ và số phải trả của kỳ sao kê hiện tại.

#### FR-10: Vay nợ và tài sản (F23) — P2
Chủ hộ có thể tạo Tài khoản tiền loại khoản vay, tiết kiệm, cho mượn/đi mượn và xem biểu đồ tài sản ròng theo thời gian.
- Tài sản ròng = tổng Số dư mọi Tài khoản tiền, trong đó khoản vay và khoản đi mượn tính là số âm; biểu đồ có một điểm cho mỗi Kỳ. `[ASSUMPTION]`

#### FR-11: Đa tiền tệ (F27) — P3, Miễn phí
Chủ hộ có thể tạo Tài khoản tiền bằng ngoại tệ; báo cáo quy đổi về Tiền chính của Hộ. Có ở mọi Gói — đổi so với tài liệu kỹ thuật (vốn xếp đa tiền tệ vào Premium) theo quyết định của chủ sản phẩm.
- Mọi số tiền được lưu kèm mã tiền tệ **ngay từ P1**, dù giao diện P1–P2 chỉ cho chọn VND. `[ASSUMPTION: giải quyết mâu thuẫn "amount số nguyên VND" trong tài liệu kỹ thuật]`
- Báo cáo quy đổi theo tỷ giá của ngày Giao dịch. Tỷ giá lấy tự động từ một nguồn công khai; Chủ hộ sửa được tỷ giá của từng Giao dịch. `[ASSUMPTION: cách quy đổi; nguồn tỷ giá do kiến trúc chọn]`

### 4.4 Quỹ và Danh mục

**Mô tả:** Quỹ trả lời câu hỏi "tiền này để làm gì"; Danh mục trả lời "tiền đã tiêu vào việc gì". Từ P3, Gói Miễn phí **giới hạn số Quỹ chung**; Quỹ riêng không giới hạn. Realizes UJ-2, UJ-3.

#### FR-12: Danh mục
Chủ hộ có thể tạo, sửa, ẩn, sắp xếp Danh mục Thu/Chi hai cấp (cha/con). Hộ mới có bộ Danh mục mặc định theo ngôn ngữ của người tạo Hộ (FR-44).
- Danh mục đã ẩn không hiện khi ghi Giao dịch mới; Giao dịch cũ vẫn giữ Danh mục đó, vẫn hiện tên và vẫn được tính trong báo cáo. `[ASSUMPTION]`

#### FR-13: Quỹ chung và Quỹ riêng (F04)
Chủ hộ có thể tạo, sửa, lưu trữ Quỹ chung; Chủ hộ và Người ghi có thể tạo, sửa Quỹ riêng của mình (FR-5). Một Giao dịch gắn tối đa một Quỹ (mỗi Dòng tách gắn một Quỹ).
- (Áp dụng từ P3) Ở Gói Miễn phí, tạo Quỹ chung vượt giới hạn bị chặn và app giới thiệu Gói trả phí. Con số giới hạn chỉnh từ xa được, không cần phát hành app (FR-36, Q3). Quỹ chung đã lưu trữ không tính vào giới hạn. `[ASSUMPTION]`
- Lưu trữ Quỹ không xoá Giao dịch của Quỹ và báo cáo lịch sử vẫn đúng; Quỹ đã lưu trữ không gắn được Giao dịch mới cho tới khi Chủ hộ bỏ lưu trữ. `[ASSUMPTION]`
- **Riêng tư của Quỹ riêng** — thực thi ở máy chủ, không chỉ ẩn trên giao diện.
  - Tên, Số dư và danh sách Giao dịch của một Quỹ riêng chỉ chủ Quỹ xem được. Chủ hộ không có ngoại lệ: Chủ hộ chịu trách nhiệm cả sổ nhưng không đọc được Quỹ riêng của người khác, kể cả của vợ/chồng.
  - Với Thành viên khác, kể cả Chủ hộ, Giao dịch gắn Quỹ riêng đó vẫn hiện trong sổ và vẫn tính vào Số dư Tài khoản tiền, nhưng trường Quỹ chỉ hiện "Quỹ riêng", không có tên.
  - Trong báo cáo, các Quỹ riêng này gộp thành một dòng "Quỹ riêng".
  - Quy tắc áp cho mọi nơi dữ liệu đi ra: Lịch sử sửa (FR-15), báo cáo (FR-24, FR-27), tìm kiếm và lọc (FR-25), file xuất (FR-31), dữ liệu gửi Trợ lý AI (FR-41, CR-9), thông báo đẩy. `[ASSUMPTION]`
- Quỹ riêng của Thành viên rời Hộ hoặc xoá tài khoản được lưu trữ ẩn danh (FR-6, FR-31).
- Khi Hộ về Gói Miễn phí (FR-34) và số Quỹ chung vượt giới hạn: không Quỹ nào bị xoá; các Quỹ chung vượt giới hạn (tạo sau cùng) chuyển sang chỉ đọc — không gắn thêm Giao dịch mới, còn Giao dịch đã gắn vẫn sửa được các trường khác — cho đến khi Hộ có Gói trả phí trở lại hoặc Chủ hộ lưu trữ bớt Quỹ chung. `[ASSUMPTION]`

### 4.5 Giao dịch

**Mô tả:** Trái tim của sản phẩm: ghi nhanh, ghi offline, ghi đúng. Realizes UJ-2, UJ-3, UJ-5.

#### FR-14: Ghi Giao dịch (F05)
Chủ hộ và Người ghi có thể tạo, sửa, xoá Giao dịch Thu, Chi, Chuyển khoản nội bộ với số tiền, ngày giờ, Tài khoản tiền, Danh mục, Quỹ, ghi chú, Tag.
- Chuyển khoản nội bộ là **một** bản ghi có Tài khoản tiền nguồn và đích; không xuất hiện trong tổng Thu hay Chi.
- Mỗi Giao dịch lưu Người tạo và người sửa cuối.
- Xoá Giao dịch là xoá mềm, khôi phục được trong 30 ngày. `[ASSUMPTION: thời hạn]`

#### FR-15: Lịch sử sửa
Mọi Thành viên có thể xem Lịch sử sửa của một Giao dịch: ai sửa, lúc nào, giá trị trước và sau. Tên Quỹ riêng mà người xem không được xem chi tiết hiện là "Quỹ riêng" (FR-13). `[ASSUMPTION: Lịch sử sửa là tính năng mới, tài liệu kỹ thuật chưa có]`
- Khi hai Thành viên sửa cùng Giao dịch lúc mất mạng, bản có thời điểm sửa trên thiết bị muộn hơn được giữ, bản còn lại nằm trong Lịch sử sửa; không bản sửa nào mất hẳn. Realizes UJ-2.
- Xung đột được giải quyết theo cả Giao dịch, không ghép từng trường. Xoá thắng sửa; Giao dịch bị xoá vẫn khôi phục được (FR-14). Nếu thời điểm sửa trên thiết bị muộn hơn giờ máy chủ lúc nhận (đồng hồ máy chạy nhanh), hệ thống dùng giờ máy chủ lúc nhận. `[ASSUMPTION]`

#### FR-16: Nhập nhanh (F17)
Chủ hộ và Người ghi có thể tạo Mẫu giao dịch và ghi từ Mẫu bằng một chạm; ô số tiền tự tính phép tính (`+ − × ÷`).
- Từ lúc mở app (đã mở khoá) đến lúc lưu một Giao dịch từ Mẫu không quá 3 thao tác. `[ASSUMPTION: mục tiêu UX]`
- Mục tiêu trên áp dụng cho cả app Android lẫn bản web trên trình duyệt điện thoại (FR-21), ngay từ P1.

#### FR-17: Giao dịch định kỳ (F16)
Chủ hộ và Người ghi có thể tạo Giao dịch định kỳ Thu, Chi, Chuyển khoản nội bộ theo ngày/tuần/tháng/năm; sửa hoặc bỏ qua một lần mà không đổi cả chuỗi.
- Một lần lặp chỉ sinh đúng một Giao dịch dù nhiều thiết bị trong Hộ cùng mở app.
- Lần lặp đến hạn khi tất cả thiết bị đều mất mạng sẽ được sinh khi thiết bị đầu tiên có mạng trở lại, với ngày giờ đúng của lần lặp.
- Chỉ thiết bị của Thành viên được ghi sinh lần lặp, khi app được mở lúc có mạng; thiết bị của Người xem không sinh. `[ASSUMPTION]`

#### FR-18: Tách Giao dịch (F21) — P2
Chủ hộ và Người ghi có thể tách một Giao dịch thành nhiều Dòng tách, mỗi dòng một Danh mục và Quỹ.
- Tổng Dòng tách phải bằng số tiền Giao dịch; app không cho lưu nếu lệch.
- Báo cáo theo Danh mục/Quỹ tính theo từng Dòng tách.

#### FR-19: Ảnh hoá đơn (F25) — P2
Chủ hộ và Người ghi có thể đính kèm ảnh vào Giao dịch.
- Ảnh được nén trước khi tải lên.
- (Áp dụng từ P3) Gói Miễn phí có giới hạn dung lượng ảnh mỗi Hộ (Q3). `[ASSUMPTION: giới hạn dung lượng ảnh vẫn thuộc khác biệt Gói như tài liệu gốc]`

### 4.6 Đồng bộ và đa nền tảng

**Mô tả:** Một sổ, mọi thiết bị, có mạng hay không. Realizes UJ-2, UJ-3.

#### FR-20: Ghi offline và đồng bộ (F06)
Mọi Thành viên xem được sổ khi mất mạng; Thành viên được ghi tạo, sửa được Giao dịch khi mất mạng. Thay đổi tự đồng bộ khi có mạng lại.
- Mỗi Giao dịch chưa đồng bộ có dấu hiệu nhìn thấy được; dấu biến mất khi đã đồng bộ.
- Khi các thiết bị đều có mạng, thay đổi trên một máy hiện trên máy kia trong thời gian của NFR-2.

#### FR-21: Bản web (F09)
Thành viên có thể dùng toàn bộ tính năng của sổ trên trình duyệt, cả máy tính lẫn điện thoại, và cài như PWA.
- Bản web chạy độc lập: không cần điện thoại mở app hay cùng mạng Wi-Fi, và không khoá app mobile trong lúc dùng (khác PC Manager của Money Manager).
- Trên máy tính, bố cục tận dụng màn hình rộng cho việc đối chiếu: danh sách Giao dịch dạng bảng, lọc nhiều điều kiện cùng lúc (FR-25). Realizes UJ-3.
- **Từ P1**, trên trình duyệt điện thoại (kể cả Safari trên iPhone), bố cục một cột vừa màn hình và ghi nhanh từ Mẫu đạt cùng mục tiêu số thao tác như app Android (FR-16). Đây là cách người dùng iPhone ghi sổ ở P1–P2 (§9.1). Realizes UJ-1, UJ-2.
- Bản web ghi được khi mất mạng (FR-20) sau khi đã mở ít nhất một lần lúc có mạng. `[ASSUMPTION]`
- Trên bản web, khoá app (FR-2) dùng PIN; sinh trắc học chỉ có khi trình duyệt hỗ trợ. Tính năng phụ thuộc nền tảng (widget, thông báo đẩy) có thể bị giới hạn trên bản web cho tới khi có app iOS; giới hạn cụ thể ở [addendum.md](addendum.md) §10. `[ASSUMPTION]`
- Bản web không có quảng cáo (FR-35).

#### FR-22: Widget (F26) — P2 (Android), P3 (iOS)
Người dùng có thể đặt widget trên màn hình chính để ghi nhanh và xem tổng thu chi Kỳ hiện tại.
- Widget theo quyền Vai trò: Người xem và Người ghi tạm khoá không thấy nút ghi. `[ASSUMPTION]`
- Khi khoá app (FR-2) đang bật, widget không hiện số tiền. `[ASSUMPTION]`

### 4.7 Báo cáo, Ngân sách, tìm kiếm

**Mô tả:** Biết tiền đi đâu, theo Kỳ của Hộ. Realizes UJ-3.

#### FR-23: Kỳ tuỳ chỉnh (F20)
Chủ hộ có thể chọn ngày bắt đầu Kỳ (1–28); mọi báo cáo và Ngân sách tính theo Kỳ này.
- Đổi ngày bắt đầu Kỳ thì báo cáo các Kỳ cũ được tính lại theo quy tắc mới.
- Ngân sách (FR-26) áp ngày bắt đầu mới từ Kỳ kế tiếp; Ngân sách của Kỳ hiện tại giữ nguyên tới hết Kỳ. `[ASSUMPTION]`

#### FR-24: Báo cáo cơ bản (F07)
Thành viên có thể xem Thu, Chi, chênh lệch theo Kỳ, theo Danh mục, theo Quỹ, theo Tài khoản tiền, theo Người tạo.
- Chuyển khoản nội bộ không bao giờ xuất hiện trong tổng Thu hay Chi.
- Trong báo cáo theo Quỹ, các Quỹ riêng mà người xem báo cáo không được xem chi tiết gộp thành một dòng "Quỹ riêng" không tên (FR-13).

#### FR-25: Tìm kiếm và hiển thị (F19)
Thành viên có thể tìm theo ghi chú, lọc theo Tài khoản tiền, Danh mục, Quỹ, Người tạo, Tag, khoảng thời gian; xem dạng lịch; chọn giao diện sáng/tối.
- Lọc nhiều điều kiện cùng lúc lấy những Giao dịch thoả tất cả điều kiện; danh sách kết quả hiện tổng Thu và tổng Chi của kết quả. `[ASSUMPTION]`
- Không tìm hay lọc được theo Quỹ riêng mà người tìm không được xem chi tiết (FR-13).

#### FR-26: Ngân sách cơ bản (F24) — P2, Miễn phí
Chủ hộ có thể đặt Ngân sách theo Danh mục cho mỗi Kỳ; mọi Thành viên xem được biểu đồ Ngân sách so với thực chi.
- Ngân sách của Kỳ trước được sao làm mặc định cho Kỳ mới; phần dư hoặc phần vượt không chuyển sang Kỳ sau (việc đó thuộc Ngân sách nâng cao, FR-27). `[ASSUMPTION]`

#### FR-27: Báo cáo nâng cao (F14) — P3
Thành viên có thể xem xu hướng nhiều Kỳ, so sánh Kỳ và xuất PDF/Excel; Chủ hộ có thể dùng Ngân sách nâng cao (§3).
- File PDF/Excel chỉ chứa dữ liệu người xuất được xem (FR-13).
- `[ASSUMPTION: thuộc Gói trả phí như tài liệu gốc — chờ xác nhận, Q4]`

### 4.8 Thông báo nhắc — P2

**Mô tả:** Nhắc đúng lúc để sổ không bị sót. Realizes UJ-5. `[ASSUMPTION: cả tính năng — tài liệu kỹ thuật có dịch vụ đẩy thông báo nhưng chưa định nghĩa thông báo nào]`

#### FR-28: Nhắc Giao dịch định kỳ
Thành viên nhận thông báo đẩy trước ngày đến hạn của Giao dịch định kỳ (mặc định trước 1 ngày, tắt được).

#### FR-29: Cảnh báo Ngân sách
Chủ hộ và Người ghi nhận thông báo khi số đã chi của một Danh mục đạt 80% và 100% Ngân sách (tắt được).
- Nội dung thông báo không hiện số tiền trên màn hình khoá nếu khoá app (FR-2) đang bật.

### 4.9 Dữ liệu của người dùng: nhập, xuất, xoá

**Mô tả:** Người dùng mang dữ liệu vào và mang ra được; xoá được khi muốn. Một phần là yêu cầu pháp lý (§7). Realizes UJ-1, UJ-3.

#### FR-30: Nhập từ Money Manager (F15)
Chủ hộ có thể nhập file xuất Excel/CSV của Money Manager (Realbyte): Tài khoản tiền, Danh mục, Giao dịch.
- Trước khi ghi, app hiện bản xem trước, số dòng hợp lệ, và từng dòng lỗi với lý do.
- Danh mục/Tài khoản tiền chưa có được đề xuất tạo mới hoặc ánh xạ vào cái có sẵn.
- Nhập lại cùng một file không tạo Giao dịch trùng. `[ASSUMPTION]`

#### FR-31: Xuất dữ liệu và xoá tài khoản (F08 + pháp lý + Google Play)
Chủ hộ có thể xuất toàn bộ dữ liệu Hộ ra CSV/JSON. Người dùng có thể tự xoá tài khoản của mình và dữ liệu đi kèm; Chủ hộ có thể xoá cả Hộ. Xoá tài khoản là **điều kiện bắt buộc để đưa app lên Google Play** (CR-10), nên có từ bản đầu tiên phát hành qua Google Play.

**Xuất dữ liệu**
- File xuất dùng tên cột theo Ngôn ngữ giao diện (FR-43) và tuân theo quy tắc riêng tư của Quỹ riêng (FR-13).

**Xoá tài khoản**
- **Hai đường vào:** (1) trong app, ở Cài đặt → Tài khoản, tìm được không quá 3 lần chạm từ màn hình chính; (2) trên bản web (FR-21), qua một link công khai không cần cài app — người đã gỡ app vẫn đăng nhập và xoá được. Link này được khai báo trong mục An toàn dữ liệu (Data safety) trên Google Play.
- Người dùng tự hoàn tất việc xoá, không phải gửi email hay liên hệ hỗ trợ. Xoá được xác nhận hai bước.
- Xoá là xoá thật tài khoản đăng nhập và dữ liệu cá nhân đi kèm, không phải chỉ vô hiệu hoá hay tạm khoá. Có hiệu lực hoàn toàn trong thời hạn công bố ở chính sách bảo mật. `[ASSUMPTION: thời hạn cụ thể — Q7]`
- Dữ liệu được giữ lại sau khi xoá (vì nghĩa vụ pháp lý hoặc vì thuộc Hộ còn Thành viên khác) và thời hạn giữ được nêu rõ trên màn hình xác nhận và trong chính sách bảo mật.
- Người dùng bị xoá không còn trong Hộ nào; Giao dịch họ tạo trong Hộ còn Thành viên khác vẫn ở lại Hộ nhưng tên Người tạo đổi thành "Thành viên cũ". Quỹ riêng của họ xử lý như khi rời Hộ (FR-6). `[ASSUMPTION]`
- Hộ mà người xoá là Thành viên duy nhất bị xoá cùng tài khoản.
- Chủ hộ của một Hộ còn Thành viên khác **không bị chặn xoá tài khoản**: ngay trong luồng xoá, app yêu cầu chọn Chủ hộ mới; nếu bỏ qua, quyền Chủ hộ chuyển cho Người ghi vào Hộ sớm nhất, không có Người ghi thì cho Thành viên vào Hộ sớm nhất. `[ASSUMPTION]`
- Người dùng đang là người mua Gói trả phí: trước khi xoá, app nhắc rằng gói đăng ký phải tự huỷ trên Google Play/App Store (app không huỷ thay được) và mở trang quản lý gói của cửa hàng. Khi tài khoản bị xoá, Hộ đang được áp Gói đó về Gói Miễn phí theo FR-34.
- Rút lại đồng ý xử lý dữ liệu (CR-1) được xử lý như yêu cầu xoá tài khoản, qua cùng màn hình xác nhận hai bước. `[ASSUMPTION]`
- Từ P3, app iOS có cùng luồng xoá trong app theo yêu cầu của App Store.

#### FR-49: Khôi phục từ file xuất của OurMoney — P2
Chủ hộ có thể tạo Hộ mới từ file JSON do OurMoney xuất (FR-31), để khôi phục hoặc chuyển dữ liệu. `[ASSUMPTION: tính năng mới — xử lý phàn nàn "sao lưu và khôi phục khó hiểu" về app gốc]`
- Khôi phục luôn vào một Hộ mới, không trộn vào Hộ đang có, để không sinh Giao dịch trùng. `[ASSUMPTION]`
- Trước khi ghi, app hiện bản xem trước như FR-30; file hỏng hoặc khác phiên bản định dạng được báo lỗi rõ.
- Thành viên không được khôi phục theo; Giao dịch giữ tên Người tạo dạng chữ, và Chủ hộ mời lại Thành viên qua Lời mời (FR-4). `[ASSUMPTION]`
- Người dùng không cần tự giữ file này để dữ liệu an toàn: dữ liệu đã được sao lưu ở máy chủ (NFR-9).

### 4.10 Làm quen lần đầu — P2

**Mô tả:** App gốc bị chê "khó làm quen, không có hướng dẫn". OurMoney dẫn người mới tới Giao dịch đầu tiên nhanh nhất có thể. Realizes UJ-1. `[ASSUMPTION: cả tính năng — tài liệu gốc chưa có]`

#### FR-32: Luồng làm quen
Người dùng mới được dẫn qua: tạo Hộ hoặc nhập Lời mời → (tuỳ chọn) nhập từ Money Manager → tạo Tài khoản tiền đầu tiên → ghi Giao dịch đầu tiên → mời Thành viên.
- Mỗi bước bỏ qua được và làm lại được sau trong cài đặt.
- Người được mời vào Hộ có sẵn dữ liệu thì bỏ qua các bước tạo Hộ và Tài khoản tiền.

### 4.11 Gói trả phí và quảng cáo — P3

**Mô tả:** Hai nguồn thu, cùng ra ở P3: quảng cáo ở Gói Miễn phí trên app mobile, và Gói trả phí (Premium, AI Ultra Plus) do một Thành viên mua rồi áp cho một Hộ. P1–P2 không có quảng cáo và chưa bán Gói trả phí. Chi tiết khác biệt Gói ở §5. Realizes UJ-4, UJ-6.

#### FR-33: Mua Gói trả phí (F12) — P3
Chủ hộ và Người ghi (kể cả Người ghi tạm khoá, FR-5) có thể mua Premium hoặc AI Ultra Plus qua Google Play hoặc App Store, theo tháng hoặc theo năm, áp cho một Hộ mình chọn, và nâng/hạ giữa hai Gói này.
- Lúc mua, người mua chọn một Hộ mà mình đang là Chủ hộ hoặc Người ghi để áp Gói. Mỗi Gói trả phí áp cho đúng một Hộ tại một thời điểm.
- Người mua chuyển được Gói sang một Hộ khác của mình bất cứ lúc nào; Hộ mới có Gói ngay, Hộ cũ về Gói Miễn phí ngay theo FR-34.
- Gói đi theo người mua: người mua rời Hộ hoặc bị xoá khỏi Hộ (FR-6), hay xoá tài khoản (FR-31), thì Hộ đó mất Gói ngay và về Gói Miễn phí theo FR-34. Người mua chọn Hộ khác của mình để áp; trong lúc chưa chọn, Gói ở trạng thái chưa áp. `[ASSUMPTION: trạng thái chưa áp]`
- Nếu Hộ đã có Gói trả phí đang áp, app cảnh báo Thành viên khác trước khi thanh toán, nói rõ Gói nào, ai mua, ngày hết hạn. Nếu Hộ vẫn được áp hai Gói, Hộ hưởng Gói cao hơn; khi một Gói rời đi hoặc hết hạn, Hộ giữ Gói còn lại. `[ASSUMPTION]`
- Nâng từ Premium lên AI Ultra Plus có hiệu lực ngay; hạ xuống có hiệu lực từ chu kỳ thanh toán sau, theo quy tắc của cửa hàng. `[ASSUMPTION]`
- Gói trả phí áp dụng cho mọi Thành viên của Hộ trên mọi thiết bị, kể cả bản web, trong vòng 1 phút sau khi thanh toán thành công hoặc sau khi chuyển Gói.
- Quyền lợi Gói do máy chủ quyết định sau khi xác minh với cửa hàng; app không tự mở Gói trả phí.
- Chỉ người mua huỷ hoặc gia hạn được, qua cửa hàng. Người mua khôi phục được giao dịch mua trên thiết bị mới.
- Mọi Thành viên thấy Gói đang áp, người mua và ngày hết hạn trong cài đặt Hộ.
- Người mua bị đổi Vai trò thành Người xem vẫn giữ Gói đang áp cho Hộ đó. `[ASSUMPTION]`

#### FR-34: Hộ mất Gói trả phí — P3
Khi Gói trả phí đang áp cho Hộ hết hạn mà không gia hạn, hoặc rời Hộ cùng người mua (FR-33), Hộ trở về Gói Miễn phí mà không mất dữ liệu — trừ khi Hộ còn Gói trả phí khác đang áp. Hết hạn có hiệu lực khi hết chu kỳ thanh toán; rời Hộ, chuyển Gói hoặc xoá tài khoản có hiệu lực ngay.
- Không Thành viên nào bị xoá khỏi Hộ.
- Nếu Hộ có hơn 1 Người ghi, Chủ hộ chọn một Người ghi giữ quyền ghi; những Người ghi còn lại thành Người ghi tạm khoá (§3) cho đến khi Hộ có Gói trả phí trở lại.
- Chủ hộ chọn được từ khi app báo Gói sắp hết hạn (7 ngày trước), hoặc ngay khi Hộ mất Gói vì lý do khác, và đổi lựa chọn được bất cứ lúc nào sau đó. Khi Chủ hộ chưa chọn, Người ghi vào Hộ sớm nhất giữ quyền ghi. Khi Người ghi đang giữ quyền ghi rời Hộ, Người ghi tạm khoá vào Hộ sớm nhất có lại quyền ghi. `[ASSUMPTION]`
- Người ghi tạm khoá không chiếm chỗ Người xem. Chủ hộ có thể đổi Người ghi tạm khoá thành Người xem nếu còn chỗ (FR-6).
- Hộ có Người ghi tạm khoá hoặc vượt 3 Thành viên vẫn giữ mọi Thành viên nhưng không mời thêm được ai đến khi có Gói trả phí trở lại hoặc tự giảm về đúng giới hạn.
- Quỹ chung vượt giới hạn xử lý theo FR-13. Ảnh đã tải vẫn giữ; ảnh mới bị chặn khi Hộ vượt dung lượng ảnh của Gói Miễn phí (FR-19). `[ASSUMPTION]`
- Hạn mức Lượt AI về mức Miễn phí từ lần đặt lại kế tiếp (00:00 giờ Việt Nam, FR-40). `[ASSUMPTION]`
- Quảng cáo xuất hiện lại (FR-35).

#### FR-35: Quảng cáo (F11) — P3
Gói Miễn phí trên app mobile hiển thị quảng cáo không cá nhân hoá. Thời điểm ra mắt: §9.3.
- Không có quảng cáo nào chắn luồng ghi Giao dịch (từ lúc mở form tới lúc lưu xong).
- Định dạng: banner; quảng cáo toàn màn hình chỉ ở điểm chuyển màn hình ngoài luồng ghi. `[ASSUMPTION]`
- Vị trí và tần suất quảng cáo chỉnh từ xa, không cần phát hành app (FR-36).
- Không có quảng cáo trên bản web `[ASSUMPTION: tài liệu kỹ thuật chỉ nói bản web giai đoạn đầu]`; không có quảng cáo khi Hộ có Gói trả phí; Thành viên trẻ em (FR-47) không bao giờ thấy quảng cáo.
- Không chia sẻ dữ liệu chi tiêu với mạng quảng cáo (§7).
- Điều kiện trước khi bật: `app-ads.txt` trên website (FR-48).

### 4.12 Điều khiển từ xa

**Mô tả:** Chủ sản phẩm điều chỉnh hành vi app mà không cần phát hành lại.

#### FR-36: Cấu hình từ xa
Chủ sản phẩm có thể bật/tắt tính năng, chỉnh giới hạn từng Gói (số Thành viên, số Quỹ chung, dung lượng ảnh, Lượt AI mỗi ngày), tần suất quảng cáo, và đặt phiên bản app tối thiểu.
- App dưới phiên bản tối thiểu hiện màn hình bắt buộc cập nhật, không cho ghi tiếp.

### 4.13 Trợ lý AI — P3

**Mô tả:** Chủ hộ và Người ghi ghi Giao dịch bằng câu nhắn tự nhiên (tiếng Việt hoặc tiếng Anh, FR-46) hoặc ảnh hoá đơn. Trợ lý AI hiểu số tiền viết kiểu đời thường ("20k", "1tr2", "50 nghìn"), suy ra loại Giao dịch, Danh mục, Tài khoản tiền, Quỹ, thời gian, rồi trả về Giao dịch đề xuất. **Không có gì vào sổ khi Người dùng chưa xác nhận.** Số Lượt AI mỗi ngày tuỳ Gói. Trợ lý AI cần mạng; khi mất mạng, app mở form ghi tay. Người xem và Người ghi tạm khoá không dùng Trợ lý AI vì không có quyền ghi. Tính năng này đổi so với tài liệu kỹ thuật (vốn loại tính năng AI phân loại giao dịch) theo quyết định của chủ sản phẩm. Realizes UJ-6.

#### FR-37: Ghi bằng tin nhắn
Chủ hộ và Người ghi có thể nhắn cho Trợ lý AI một câu mô tả khoản thu/chi/chuyển và nhận lại Giao dịch đề xuất.
- "vừa mua đồ ăn sáng hết 20k" → Chi, 20.000đ, Danh mục ăn sáng (hoặc gần nhất trong Danh mục của Hộ), thời điểm hiện tại.
- Hiểu cách viết số tiền đời thường: `20k`, `20 nghìn`, `1tr2`, `1,2 triệu`, `500 cành`. `[ASSUMPTION: bộ cách viết cụ thể do UX/thử nghiệm chốt]`
- Hiểu thời gian tương đối: "hôm qua", "sáng nay", "thứ 7 tuần trước".
- Một tin nhắn nhắc nhiều khoản ("cà phê 30k, gửi xe 5k") → nhiều Giao dịch đề xuất, xác nhận từng cái hoặc tất cả.
- Thiếu số tiền → Trợ lý AI hỏi lại thay vì đoán; câu trả lời của Người dùng cho câu hỏi lại không tính thêm Lượt AI. `[ASSUMPTION]`
- Trường nào Trợ lý AI tự suy ra (không có trong câu nhắn) được đánh dấu để Người dùng biết cần kiểm tra.
- Tin nhắn không phải khoản thu/chi → Trợ lý AI trả lời rằng chỉ hỗ trợ ghi Giao dịch, không tạo đề xuất; tin nhắn này vẫn tính 1 Lượt AI (FR-40).

#### FR-38: Ghi bằng ảnh hoá đơn
Chủ hộ và Người ghi có thể chụp hoặc chọn ảnh hoá đơn/biên lai gửi cho Trợ lý AI và nhận lại Giao dịch đề xuất.
- Trích tổng tiền, ngày giờ, tên cửa hàng; khi hoá đơn có nhiều món thuộc nhiều Danh mục, đề xuất Dòng tách (FR-18).
- Ảnh được đính kèm vào Giao dịch khi xác nhận (FR-19) và tính vào dung lượng ảnh của Hộ.
- Ảnh mờ, không phải hoá đơn hoặc không đọc được tổng tiền → Trợ lý AI nói rõ lý do và mời chụp lại hoặc ghi tay; ảnh này vẫn tính 1 Lượt AI (FR-40).

#### FR-39: Xác nhận trước khi lưu
Mọi Giao dịch đề xuất hiện dạng thẻ có đủ trường, sửa được ngay trên thẻ, với hai lựa chọn Xác nhận hoặc Bỏ.
- Chỉ khi Xác nhận, Giao dịch mới vào sổ và đồng bộ tới các Thành viên khác.
- Giao dịch vào sổ qua Trợ lý AI được đánh dấu nguồn "Trợ lý AI" và lưu ai xác nhận.
- Giao dịch đề xuất chưa xử lý được giữ trong khung trò chuyện tới 00:00 giờ Việt Nam (cùng mốc đặt lại của FR-40) rồi tự huỷ. `[ASSUMPTION]`

#### FR-40: Hạn mức Lượt AI theo Gói
Hệ thống giới hạn số Lượt AI mỗi Hộ mỗi ngày: **Miễn phí 5**, **Premium 50**, **AI Ultra Plus không giới hạn**.
- Hạn mức tính chung cho cả Hộ, không theo từng Thành viên, và đặt lại lúc 00:00 giờ Việt Nam. `[ASSUMPTION: mốc đặt lại]`
- Tính 1 Lượt AI: mỗi tin nhắn hoặc ảnh Người dùng gửi đi, kể cả tin nhắn ngoài chủ đề (FR-37) và ảnh không đọc được (FR-38). `[ASSUMPTION]`
- Không tính: sửa thẻ, xác nhận, bỏ; câu trả lời của Người dùng cho câu hỏi lại của Trợ lý AI (FR-37); lần gửi lỗi do hệ thống.
- Số lượt còn lại luôn hiện trong khung trò chuyện.
- Hết lượt: Trợ lý AI báo hết, mở form ghi tay với nguyên văn câu vừa nhắn (nếu có) trong ô ghi chú, và giới thiệu Gói cao hơn.
- AI Ultra Plus có ngưỡng sử dụng hợp lý chống lạm dụng (Q10); vượt ngưỡng thì tạm chậm lại chứ không chặn hẳn. Hành vi "chậm lại" cụ thể được chốt cùng Q10. `[ASSUMPTION]`
- Hạn mức từng Gói chỉnh từ xa được (FR-36). Các con số trên là tạm thời cho tới khi có ước tính chi phí mỗi Lượt AI (§5).

#### FR-41: Đề xuất theo thói quen của Hộ
Trợ lý AI dùng Danh mục, Tài khoản tiền, Quỹ và Mẫu giao dịch của chính Hộ khi đề xuất, không tự tạo Danh mục mới. Trong các Quỹ riêng, chỉ dùng Quỹ riêng của chính người nhắn (FR-13).
- Khi Thành viên sửa Danh mục trên thẻ đề xuất, lần sau câu nhắn tương tự trong Hộ ưu tiên Danh mục đã sửa. `[ASSUMPTION]`
- Tài khoản tiền mặc định khi câu nhắn không nói rõ: Tài khoản tiền Thành viên đó dùng gần nhất. `[ASSUMPTION]`

#### FR-42: Đồng ý và bật/tắt Trợ lý AI
Lần đầu dùng, Người dùng được giải thích dữ liệu nào gửi tới nhà cung cấp AI và phải đồng ý riêng (CR-9). `[ASSUMPTION: đồng ý riêng, tách khỏi đồng ý ở CR-1]` Người dùng tắt được Trợ lý AI cho mình; Chủ hộ tắt được cho cả Hộ.
- Tắt Trợ lý AI không ảnh hưởng Giao dịch đã ghi.
- Thành viên trẻ em không dùng Trợ lý AI (FR-47).

#### NFR riêng của Trợ lý AI
- Thời gian từ lúc gửi tới lúc nhận Giao dịch đề xuất: ≤ 5 giây với tin nhắn, ≤ 10 giây với ảnh, ở 90% trường hợp. `[ASSUMPTION]`
- Đo và cảnh báo chi phí AI: theo NFR-4.

#### Ngoài phạm vi bản đầu của Trợ lý AI
- Hỏi đáp về chi tiêu ("tháng này ăn uống hết bao nhiêu?"), tư vấn tài chính. `[ASSUMPTION — Q9]`
- Nhắn bằng giọng nói.
- Trợ lý AI tự ghi vào sổ không cần xác nhận.

### 4.14 Ngôn ngữ và định dạng

**Mô tả:** App hỗ trợ **tiếng Việt và tiếng Anh**, và được xây để thêm ngôn ngữ khác sau này mà không phải sửa tính năng. Ngôn ngữ là lựa chọn của từng Người dùng, không phải của Hộ: trong cùng một Hộ, Minh dùng tiếng Việt và một Thành viên khác dùng tiếng Anh vẫn xem chung một sổ. Phục vụ cả gia đình có thành viên người nước ngoài hoặc người nước ngoài sống ở Việt Nam. `[ASSUMPTION: thị trường vẫn là Việt Nam; ngôn ngữ theo từng Người dùng]`

#### FR-43: Chọn ngôn ngữ giao diện
Người dùng có thể chọn Ngôn ngữ giao diện (tiếng Việt hoặc tiếng Anh) trong cài đặt; lần đầu mở app, ngôn ngữ mặc định theo ngôn ngữ thiết bị.
- P1: khung đa ngôn ngữ đủ và tiếng Việt hoàn chỉnh; tiếng Anh có thể chưa đủ mọi màn hình (chỗ chưa dịch hiện tiếng Việt), và ngôn ngữ thiết bị chưa hỗ trợ mặc định tiếng Việt. Từ P2, tiếng Anh hoàn chỉnh cho mọi màn hình, và ngôn ngữ thiết bị chưa hỗ trợ mặc định tiếng Anh. `[ASSUMPTION]`
- Đổi ngôn ngữ có hiệu lực ngay, không cần đăng nhập lại, và đồng bộ theo Người dùng trên mọi thiết bị.
- Mọi chữ do app tạo ra đều theo ngôn ngữ đã chọn: màn hình, thông báo lỗi, thông báo đẩy (FR-28, FR-29), email, luồng làm quen (FR-32), màn hình đồng ý và chính sách bảo mật (CR-1, CR-2), file xuất (tên cột trong FR-31).
- Bản web dùng cùng lựa chọn ngôn ngữ với app.
- Từ P2, trang giới thiệu trên Google Play/App Store có cả hai ngôn ngữ.

#### FR-44: Dữ liệu người dùng không bị dịch
Tên Danh mục, Tài khoản tiền, Quỹ, Mẫu giao dịch, ghi chú là dữ liệu của Hộ, hiện đúng như người tạo đã nhập, không tự dịch khi đổi ngôn ngữ.
- Bộ Danh mục mặc định của Hộ mới (FR-3, FR-12) được tạo theo ngôn ngữ của người tạo Hộ; sau đó là dữ liệu của Hộ như mọi Danh mục khác. `[ASSUMPTION]`

#### FR-45: Định dạng theo ngôn ngữ
Số tiền, ngày giờ, ngày đầu tuần hiển thị theo quy ước của ngôn ngữ đã chọn (ví dụ `20.000 ₫` và `24/11/2026` ở tiếng Việt; `₫20,000` và `Nov 24, 2026` ở tiếng Anh), độc lập với Tiền chính của Hộ.
- Ô nhập số tiền hiểu dấu phân cách theo Ngôn ngữ giao diện. Với tiền tệ không có phần thập phân (như VND), cả `.` và `,` đều là dấu phân cách hàng nghìn. Ô nhập luôn hiện số tiền đã hiểu trước khi lưu. `[ASSUMPTION]`

#### FR-46: Trợ lý AI song ngữ — P3
Trợ lý AI (§4.13) hiểu tin nhắn tiếng Việt và tiếng Anh (kể cả trộn lẫn hai thứ tiếng trong một câu) và trả lời theo Ngôn ngữ giao diện của Người dùng. `[ASSUMPTION: Trợ lý AI song ngữ ngay khi ra mắt]`
- "just bought breakfast 20k" cho kết quả tương đương "vừa mua đồ ăn sáng hết 20k".
- Đọc được hoá đơn in bằng tiếng Việt hoặc tiếng Anh.

#### NFR riêng của ngôn ngữ và định dạng
- Thêm một ngôn ngữ mới chỉ cần thêm bản dịch, không phải sửa hay phát hành lại logic tính năng; không có chữ hiển thị nào viết cứng trong mã.
- Giao diện chịu được chữ dài hơn tiếng Việt khoảng 40% mà không vỡ bố cục, để chuẩn bị cho ngôn ngữ sau này. `[ASSUMPTION]`
- Từ P2 (beta công khai), tính năng nào ra mắt cũng phải có đủ cả hai ngôn ngữ; không phát hành màn hình chỉ có một ngôn ngữ. Ở P1, chỉ bắt buộc tiếng Việt hoàn chỉnh (FR-43). `[ASSUMPTION]`

#### Ngoài phạm vi bản đầu của ngôn ngữ
- Ngôn ngữ viết từ phải sang trái; ngôn ngữ thứ ba (xem Q11).

### 4.15 Website công khai — P2

**Mô tả:** Một website công khai của sản phẩm, cần cho chính sách bảo mật (CR-2), cho mục developer website trên Google Play/App Store, và cho quảng cáo (FR-35). `[ASSUMPTION: tài liệu kỹ thuật có trang giới thiệu và app-ads.txt nhưng chưa thành yêu cầu]`

#### FR-48: Website công khai
Chủ sản phẩm có thể đăng một website công khai gồm trang giới thiệu, chính sách bảo mật, điều khoản và link tới bản web (FR-21), bằng tiếng Việt và tiếng Anh.
- Tên miền website trùng địa chỉ developer website khai báo trên Google Play/App Store.
- Từ P3, trước khi bật quảng cáo (FR-35), website có tệp `app-ads.txt` hợp lệ theo yêu cầu của mạng quảng cáo. Chi tiết ở [addendum.md](addendum.md) §1.

## 5. Mô hình kiếm tiền

Mọi khác biệt Gói trong bảng (giới hạn, quảng cáo, Lượt AI) chỉ áp dụng từ P3 (§9).

|  | Miễn phí | Premium (áp cho một Hộ) | AI Ultra Plus (áp cho một Hộ) |
| --- | --- | --- | --- |
| Sổ chung, đồng bộ tức thì, offline, bản web | Có | Có | Có |
| Thành viên được ghi (Chủ hộ + Người ghi) | **Tối đa 2** | Không giới hạn | Không giới hạn |
| Người xem | **Tối đa 1** | Không giới hạn | Không giới hạn |
| Tổng số Thành viên | **Tối đa 3** | Không giới hạn | Không giới hạn |
| Số Quỹ chung | **Giới hạn** (Q3) | Không giới hạn | Không giới hạn |
| Quỹ riêng | Không giới hạn `[ASSUMPTION]` | Không giới hạn | Không giới hạn |
| Quảng cáo trên app mobile | Có, vừa phải | Không | Không |
| **Lượt AI mỗi ngày (FR-40)** | **5** | 50 | Không giới hạn (có ngưỡng sử dụng hợp lý) |
| Ngân sách cơ bản (FR-26) | Có | Có | Có |
| Dung lượng ảnh hoá đơn | **Giới hạn** (Q3) | Lớn hơn `[ASSUMPTION]` | Như Premium `[ASSUMPTION]` |
| Báo cáo nâng cao, Ngân sách nâng cao, xuất PDF/Excel (FR-27) | Không `[ASSUMPTION]` | Có `[ASSUMPTION]` | Có `[ASSUMPTION]` |
| Đa tiền tệ (FR-11) | Có | Có | Có |

- **Đồng bộ luôn miễn phí** (nguyên tắc 4, §1.1).
- **Gói trả phí đi theo người mua** (quyết định của chủ sản phẩm): một Thành viên mua và áp cho một Hộ mình chọn; cả Hộ dùng chung quyền lợi (quy tắc ở FR-33, FR-34).
- **AI Ultra Plus** (quyết định của chủ sản phẩm): Gói cao nhất, dùng Trợ lý AI không giới hạn, giá cao hơn Premium vì mỗi Lượt AI tốn chi phí thật. Gồm mọi quyền lợi của Premium. `[ASSUMPTION]` Giá phải đủ bù chi phí AI của Hộ dùng nhiều nhất trong ngưỡng sử dụng hợp lý (SM-C4).
- **Giá trị cốt lõi của Premium** (quyết định của chủ sản phẩm): **bỏ quảng cáo** và **mở rộng Hộ**. Vợ chồng dùng miễn phí trọn vẹn, một người con vào xem miễn phí; nhu cầu trả tiền xuất hiện khi người thứ 3 cần ghi, khi có người thứ 4 (con thứ hai, ông bà, người giúp việc), hoặc khi muốn bỏ quảng cáo.
- `[NOTE FOR PM]` 5 Lượt AI/ngày ở Gói Miễn phí được bù bằng quảng cáo không cá nhân hoá, không có trên web; cả chi phí mỗi Lượt AI lẫn doanh thu quảng cáo mỗi Hộ đều chưa có số (SM-C4). Hạn mức 5/50 là tạm thời, chỉnh qua FR-36. Ước tính chi phí mỗi Lượt AI là điều kiện trước khi chốt giá (Q2).
- Bán theo tháng và theo năm; không bán gói trọn đời vì chi phí vận hành là chi phí định kỳ.
- Khoảng giá tham chiếu thị trường VN: 39–59 nghìn đồng/tháng, 149–449 nghìn đồng/năm (xem [research-landscape.md](research-landscape.md)). Giá chưa chốt (Q2).
- Ngân sách cơ bản là Miễn phí; chỉ Ngân sách nâng cao thuộc Gói trả phí (Q4) — sửa mâu thuẫn trong tài liệu kỹ thuật.

## 6. Yêu cầu phi chức năng xuyên suốt

- **NFR-1 Offline:** mọi thao tác xem, tạo, sửa Giao dịch dùng được khi mất mạng; không mất dữ liệu đã ghi khi app bị tắt trước lúc đồng bộ.
- **NFR-2 Đồng bộ:** khi các thiết bị đều có mạng, thay đổi hiện trên thiết bị khác trong ≤ 5 giây ở 95% trường hợp. Phụ thuộc vùng đặt dữ liệu (Q13). `[ASSUMPTION: tài liệu gốc ghi "vài giây"]`
- **NFR-3 Nền tảng:** Android, iOS, web (PWA) từ cùng một bộ mã; app iOS từ P3, trước đó người dùng iPhone dùng bản web (FR-21). Tính năng giống nhau, trừ: widget (chỉ app mobile), quảng cáo (chỉ app mobile), Sign in with Apple (chỉ app iOS), và các giới hạn của bản web ở FR-21.
- **NFR-4 Chi phí:** chi phí hạ tầng 0 USD ở giai đoạn gia đình; gần 0 USD tới khoảng 1.000 người dùng hoạt động/ngày; có cảnh báo khi chi phí vượt ngân sách đặt trước. Chi phí AI được đo riêng theo Hộ và theo Gói; có cảnh báo và có thể tạm tắt Trợ lý AI từ xa khi chi phí vượt ngân sách.
- **NFR-5 Mở rộng:** phục vụ tới 10.000 Hộ hoạt động, mỗi Hộ tới 10 Thành viên và 5.000 Giao dịch/năm, mà không phải thay kiến trúc. `[ASSUMPTION: con số]`
- **NFR-6 Bảo mật:** dữ liệu mã hoá khi truyền và khi lưu; mỗi Hộ chỉ đọc được dữ liệu của mình (FR-5); không bao giờ lưu mật khẩu ngân hàng.
- **NFR-7 Đổi được backend:** chủ sản phẩm có thể chuyển hạ tầng máy chủ mà Người dùng không phải đăng nhập lại, không mất dữ liệu, và có thể quay về hạ tầng cũ ngay khi lỗi. Cách làm ở [addendum.md](addendum.md).
- **NFR-8 Quan sát:** ghi nhận lỗi crash, số liệu sử dụng ẩn danh, cảnh báo chi phí. Số liệu sử dụng không chứa số tiền, ghi chú, tên Tài khoản tiền hay Danh mục.
- **NFR-9 Sao lưu:** dữ liệu được sao lưu định kỳ ở máy chủ, Người dùng không phải tự sao lưu; mất dữ liệu tối đa 24 giờ khi khôi phục từ sao lưu. `[ASSUMPTION: RPO]`
- **NFR-10 Độ ổn định:** tỷ lệ phiên không crash ≥ 99,5%. `[ASSUMPTION]`
- **NFR-11 Khả năng tiếp cận:** hỗ trợ cỡ chữ hệ thống và trình đọc màn hình ở các luồng ghi Giao dịch và xem báo cáo; cỡ chữ hệ thống tới 200% không làm vỡ luồng ghi Giao dịch. `[ASSUMPTION]`
- **NFR-12 Thời gian:** ngày giờ lưu theo chuẩn quốc tế (UTC), hiển thị theo múi giờ thiết bị. Các mốc theo ngày của hệ thống (đặt lại Lượt AI FR-40, huỷ Giao dịch đề xuất FR-39) dùng giờ Việt Nam.

## 7. Quyền riêng tư và pháp lý

**Căn cứ:** Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 (hiệu lực 01/01/2026) và Nghị định 356/2025/NĐ-CP (thay Nghị định 13/2023). Nghị định 356 xếp **thông tin tài khoản ngân hàng và lịch sử giao dịch vào dữ liệu cá nhân nhạy cảm**, nên OurMoney xử lý dữ liệu nhạy cảm. Dữ liệu lưu trên hạ tầng đám mây đặt ngoài Việt Nam được tính là **chuyển dữ liệu ra nước ngoài**.

| Mã | Yêu cầu | Hạn |
| --- | --- | --- |
| CR-1 | Màn hình đồng ý xử lý dữ liệu khi đăng ký, nêu rõ dữ liệu nhạy cảm và mục đích; rút lại được (rút lại được xử lý như yêu cầu xoá tài khoản, FR-31); lưu bằng chứng đồng ý (ai, lúc nào, phiên bản điều khoản). | P1 |
| CR-2 | Chính sách bảo mật công khai trên website (FR-48; cũng bắt buộc với Google Play, App Store, AdMob). Màn hình đồng ý và chính sách có bản tiếng Việt và tiếng Anh; khi hai bản khác nhau, bản tiếng Việt có giá trị. `[ASSUMPTION]` | Bản tối thiểu tiếng Việt: P1, trước lần đầu lên Google Play. Bản đầy đủ song ngữ trên website: P2 |
| CR-3 | Xuất và xoá toàn bộ dữ liệu của Người dùng hoặc cả Hộ (FR-31). | P1 |
| CR-4 | Quảng cáo không cá nhân hoá; không chia sẻ dữ liệu chi tiêu cho mạng quảng cáo (FR-35). | P3 |
| CR-5 | Nhật ký thao tác quản trị (thao tác của Chủ sản phẩm và đội vận hành trên dữ liệu người dùng) `[ASSUMPTION: phạm vi]`; quy trình xử lý và thông báo khi lộ lọt dữ liệu. | P2 |
| CR-6 | Hồ sơ đánh giá tác động xử lý dữ liệu (DPIA) và hồ sơ đánh giá chuyển dữ liệu ra nước ngoài, gửi cơ quan có thẩm quyền; hồ sơ nêu vùng đặt dữ liệu (Q13). | Trước beta công khai (P2) `[ASSUMPTION]` |
| CR-7 | Chỉ định người phụ trách bảo vệ dữ liệu cá nhân. | Trước beta công khai (P2) `[ASSUMPTION]` |
| CR-8 | Dữ liệu của Thành viên trẻ em (FR-47): Lời mời cho Thành viên trẻ em cần đồng ý của cha mẹ/người giám hộ theo luật, có lưu bằng chứng; khi có quảng cáo, Thành viên trẻ em không thấy quảng cáo. `[ASSUMPTION: ngưỡng tuổi — Q12]` | Đồng ý: trước beta công khai (P2). Quảng cáo: P3, cùng FR-35 |
| CR-9 | Trợ lý AI: (1) Đồng ý riêng trước khi gửi dữ liệu tới nhà cung cấp AI (FR-42). (2) Chỉ gửi tối thiểu cần thiết: câu nhắn/ảnh, tên Danh mục, Tài khoản tiền, Quỹ chung và Quỹ riêng của chính người nhắn, Mẫu giao dịch của Hộ, ánh xạ học từ thói quen (FR-41), giờ hiện tại. Không gửi lịch sử Giao dịch đầy đủ, Số dư hay tên Thành viên. (3) Hợp đồng với nhà cung cấp cấm dùng dữ liệu để huấn luyện và cấm lưu quá thời gian xử lý. (4) Nhà cung cấp AI được đưa vào hồ sơ chuyển dữ liệu ra nước ngoài (CR-6). (5) Lịch sử trò chuyện tự xoá sau 30 ngày. `[ASSUMPTION: thời hạn 30 ngày]` | P3 |
| CR-10 | Yêu cầu xoá tài khoản của Google Play (FR-31): xoá được trong app và qua link web không cần cài app; link khai báo ở mục An toàn dữ liệu; xoá thật dữ liệu, không chỉ vô hiệu hoá; dữ liệu giữ lại và thời hạn nêu trong chính sách bảo mật. App Store có yêu cầu tương tự khi lên iOS. | Trước lần đầu phát hành qua Google Play, kể cả kênh thử nghiệm (P1); App Store: P3 |

`[NOTE FOR PM]` Cần người có chuyên môn pháp lý xác nhận CR-6…CR-9 (thời điểm bắt buộc, có được miễn trừ cho cá nhân/khởi nghiệp không, ngưỡng tuổi trẻ em — Q12, vùng đặt dữ liệu — Q13) trước khi mở beta công khai. Mức phạt có thể tới 5% doanh thu.

## 8. Ngoài mục tiêu (Non-Goals)

- Không phải app kế toán doanh nghiệp hay hộ kinh doanh.
- Không quản lý đầu tư, chứng khoán, tiền số.
- Không giữ tiền, không chuyển tiền thật, không kết nối thanh toán — OurMoney chỉ ghi sổ.
- Không đọc thông báo ngân hàng và không đồng bộ ngân hàng trong P1–P3 (để ở backlog, §9.4).
- Không mã hoá đầu cuối, không có bản desktop native.
- Trợ lý AI không tự ghi vào sổ khi chưa có xác nhận, không tư vấn tài chính hay đầu tư, không trả lời ngoài chủ đề ghi Giao dịch (§4.13).
- Không lấy quảng cáo làm nguồn thu chính: không đánh đổi trải nghiệm ghi chép để tăng doanh thu quảng cáo (SM-C1).

## 9. Phạm vi và lộ trình phát hành

Lộ trình không gắn ngày: mỗi giai đoạn kết thúc khi đạt cổng của nó. Khi phải cắt phạm vi trong một giai đoạn, dùng nguyên tắc ở §1.1.

### 9.1 P1 — Bản cho gia đình

- **Nền tảng:** Android + web (PWA). Một người lớn trong gia đình tác giả dùng iPhone và ghi sổ qua bản web trên trình duyệt điện thoại trong P1–P2 (FR-21); app iOS từ P3 để hoãn phí Apple 99 USD/năm (quyết định của chủ sản phẩm).
- **Tính năng:** FR-1…FR-8, FR-11 (lưu mã tiền tệ, chỉ VND), FR-12…FR-17, FR-20, FR-21 (gồm ghi nhanh trên trình duyệt điện thoại), FR-23…FR-25, FR-30, FR-31, FR-36, FR-43…FR-45 (khung đa ngôn ngữ đủ từ đầu; tiếng Việt hoàn chỉnh, tiếng Anh có thể chưa đủ) `[ASSUMPTION: khung đa ngôn ngữ từ P1]`; CR-1, CR-2 (bản tối thiểu), CR-3, CR-10. Chưa áp giới hạn Gói, chưa có quảng cáo. `[ASSUMPTION: không áp giới hạn Gói ở P1]`
- **Điều kiện đưa lên Google Play:** xoá tài khoản trong app và qua link web (FR-31, CR-10) phải chạy được trước lần phát hành đầu tiên qua Google Play, kể cả kênh thử nghiệm. P1 phát hành cho gia đình qua kênh thử nghiệm của Google Play (quyết định của chủ sản phẩm), và Google Play đòi link chính sách bảo mật ngay từ lúc đó, nên trang chính sách bảo mật tối thiểu (CR-2) phải có từ P1.
- **Cổng sang P2:** SM-1 đạt.

### 9.2 P2 — Beta công khai

- **Thêm:** FR-9, FR-10, FR-18, FR-19, FR-22 (Android), FR-26, FR-28, FR-29, FR-32, FR-47, FR-48 (trang giới thiệu, chính sách), FR-49; tiếng Anh hoàn chỉnh cho mọi màn hình, và từ đây không phát hành màn hình chỉ có một ngôn ngữ (FR-43, §4.14); CR-2, CR-5…CR-7, CR-8 (đồng ý của cha mẹ cho Thành viên trẻ em). `[ASSUMPTION: tiếng Anh đủ từ P2 vì gia đình dùng tiếng Việt]`
- **Gói và quảng cáo:** chưa bán Gói trả phí và chưa có quảng cáo (quyết định của chủ sản phẩm). Chưa áp giới hạn Gói Miễn phí nào — Thành viên, Quỹ chung, dung lượng ảnh — để không làm hỏng trải nghiệm beta (Trợ lý AI chưa có nên chưa có giới hạn Lượt AI). `[ASSUMPTION]`
- **Cổng sang P3:** SM-2 và SM-3 đạt; không có lỗi mất dữ liệu nào chưa xử lý.

### 9.3 P3 — Ra mắt thương mại

- **Thêm:**
  - Nền tảng: app iOS (kèm Sign in with Apple ở FR-1, widget iOS ở FR-22).
  - Tính năng: FR-27, FR-33, FR-34, FR-35, FR-11 (ngoại tệ), FR-48 (`app-ads.txt`); Trợ lý AI FR-37…FR-42 và FR-46.
  - Pháp lý: CR-4, CR-8 (không quảng cáo cho Thành viên trẻ em), CR-9.
  - Gói: Gói AI Ultra Plus; bật bốn giới hạn Gói Miễn phí: Thành viên (2 Thành viên được ghi + 1 Người xem), số Quỹ chung, dung lượng ảnh, 5 Lượt AI/ngày. Quảng cáo ra cùng lúc với Gói trả phí và CR-8 (quyết định của chủ sản phẩm). `[ASSUMPTION: Trợ lý AI ra ở P3 vì hạn mức gắn với Gói trả phí]`
- **Thứ tự trong P3:** có thể phát hành theo hai đợt để đo riêng tác động lên SM-4 — đợt 1: app iOS, Premium, giới hạn Gói, quảng cáo, CR-4, CR-8; đợt 2: Trợ lý AI, AI Ultra Plus, CR-9. `[ASSUMPTION]`
- **Chuyển tiếp cho Hộ beta:** Hộ beta vượt giới hạn Gói Miễn phí (Thành viên, Quỹ chung, dung lượng ảnh) được xử lý theo Q5. Trong lúc chờ chốt, mặc định: Hộ beta được tặng Premium 3 tháng kể từ ngày bật giới hạn Gói; hết thời hạn thì áp FR-34 như mọi Hộ mất Gói trả phí. `[ASSUMPTION]`
- **Tiêu chí hoàn thành P3:** đo được SM-4 sau 90 ngày; SM-C1, SM-C2, SM-C4 nằm trong ngưỡng; không có lỗi mất dữ liệu hay lỗi quyền lợi Gói nào chưa xử lý. `[ASSUMPTION]`

### 9.4 Backlog — làm sau cùng

- **Đọc thông báo biến động số dư trên Android** (F10) để gợi ý Giao dịch, kèm hàng chờ xác nhận — quyết định của chủ sản phẩm: không còn là điểm khác biệt (Money Lover, MISA đã có), rủi ro chính sách Google Play và không làm được trên iOS. Khi làm: hàng chờ cho phép gán Quỹ ngay lúc xác nhận; mẫu nhận diện thông báo của từng ngân hàng chỉnh từ xa được (FR-36), không cần phát hành app.
- **Đồng bộ ngân hàng qua Casso/SePay** (F13), dự kiến thuộc Gói trả phí như tài liệu kỹ thuật vì có phí dịch vụ. `[ASSUMPTION: đi cùng F10 vì cùng nhóm nhập tự động]`
- Nguyên tắc giữ lại cho backlog: mọi Giao dịch đến từ nguồn tự động phải vào hàng chờ để Người dùng xác nhận, không ghi thẳng vào sổ.

## 10. Chỉ số thành công

**Hộ hoạt động:** Hộ có ít nhất 1 Giao dịch mới trong 7 ngày gần nhất. Dùng cho SM-3, SM-4, SM-8, SM-C3. `[ASSUMPTION]`

**Chính**
- **SM-1 Gia đình chuyển hẳn:** cả hai người lớn trong nhà tác giả chỉ ghi trên OurMoney (app Android, hoặc bản web trên điện thoại với người dùng iPhone) trong 4 tuần liên tục, không mở Money Manager; số dư các Tài khoản tiền khớp ngân hàng khi đối chiếu cuối Kỳ. Validates FR-14, FR-20, FR-21, FR-30. `[ASSUMPTION]`
- **SM-2 Giữ chân Hộ beta:** ≥ 30 Hộ beta; ≥ 40% Hộ beta còn ít nhất 1 Giao dịch/tuần ở tuần thứ 4. Validates FR-16, FR-20, FR-32. `[ASSUMPTION]`
- **SM-3 Sổ thật sự là sổ chung:** ≥ 60% Hộ hoạt động có ≥ 2 Thành viên cùng ghi Giao dịch trong một Kỳ. Validates FR-4, FR-5, FR-20 — đây là điểm khác biệt cốt lõi. `[ASSUMPTION]`
- **SM-4 Chuyển đổi trả phí:** 3–5% Hộ hoạt động được áp Gói trả phí trong 90 ngày sau P3. Validates FR-33. `[ASSUMPTION]`

**Phụ**
- **SM-5 Độ tin cậy đồng bộ:** 0 báo cáo mất Giao dịch đã ghi; tỷ lệ phiên không crash ≥ 99,5% (lấy từ NFR-10). Validates FR-15, FR-20, NFR-10.
- **SM-6 Tốc độ ghi:** trung vị thời gian từ mở form tới lưu Giao dịch ≤ 10 giây. Validates FR-16. `[ASSUMPTION]`
- **SM-7 Độ chính xác Trợ lý AI:** ≥ 80% Giao dịch đề xuất được xác nhận mà không sửa số tiền hay Danh mục. Validates FR-37, FR-38, FR-41. `[ASSUMPTION]`
- **SM-8 Trợ lý AI được dùng thật:** ≥ 30% Hộ hoạt động có ít nhất 1 Giao dịch qua Trợ lý AI mỗi tuần sau P3. Validates FR-37, FR-38. `[ASSUMPTION]`

**Chỉ số đối trọng (không tối ưu)**
- **SM-C1 Đánh giá và gỡ app:** điểm đánh giá trên Google Play/App Store ≥ 4,3 và tỷ lệ gỡ app không tăng khi tăng tần suất quảng cáo. Đối trọng với doanh thu quảng cáo và SM-4.
- **SM-C2 Bức tường Thành viên:** tỷ lệ Hộ chạm giới hạn Thành viên của Gói Miễn phí rồi bỏ app trong 7 ngày. Vượt 20% nghĩa là giới hạn đang đẩy người dùng đi thay vì tạo doanh thu, cần xem lại giới hạn (FR-36). `[ASSUMPTION: ngưỡng 20%]` Đối trọng với SM-4.
- **SM-C3 Chi phí mỗi Hộ:** chi phí hạ tầng trên mỗi Hộ hoạt động không tăng nhanh hơn số Hộ. Đối trọng với tính năng đồng bộ tức thì (SM-3).
- **SM-C4 Biên lợi nhuận AI:** chi phí AI trung bình mỗi Hộ ở từng Gói phải thấp hơn doanh thu của Gói đó (Miễn phí: thấp hơn doanh thu quảng cáo mỗi Hộ). Không tối ưu số Lượt AI dùng (SM-8) bằng mọi giá. Đối trọng với SM-8.

## 11. Rủi ro

| Rủi ro | Ảnh hưởng | Cách giảm |
| --- | --- | --- |
| **Thị trường** | | |
| Đối thủ lớn (Money Lover, MISA) thêm sổ chung có phân quyền | Mất điểm khác biệt | Ra P1 sớm; đo SM-3 để chứng minh giá trị sổ chung |
| Giới hạn Thành viên của Gói Miễn phí làm Hộ bỏ đi thay vì trả tiền | Không có doanh thu, mất người dùng | Theo dõi SM-C2; giới hạn chỉnh từ xa được |
| **Nền tảng và chuyển đổi** | | |
| Người lớn dùng iPhone phải ghi qua bản web ở P1–P2 (offline, khoá app, thông báo kém hơn app) | Bỏ dở, kẹt SM-1 | Tiêu chí ghi nhanh trên điện thoại ở FR-21; ghim bản web lên màn hình chính; đưa app iOS lên sớm hơn nếu cổng P2 kẹt vì lý do này |
| Định dạng file xuất Money Manager khác dự kiến | Không chuyển được dữ liệu cũ, kẹt SM-1 | Lấy file mẫu thật từ máy đang dùng trước khi làm FR-30 |
| So sánh tính năng với Money Manager chưa xong ở bản Android (trả góp, sao lưu Google Drive, xuất Excel chưa đối chiếu) | Thiếu tính năng ngang bằng, kẹt SM-1 | Đối chiếu trên máy Android đang dùng trước khi chốt phạm vi P1 |
| Chính sách Google Play/App Store (mua trong app, Sign in with Apple) | Chậm duyệt | Đọc chính sách trước khi làm FR-1 (iOS), FR-33 |
| Tài khoản Google Play cá nhân mới có thể phải qua thử nghiệm kín trước khi phát hành công khai | Chậm phát hành công khai | Rủ người thử từ sớm |
| **Kỹ thuật và chi phí** | | |
| Xung đột khi hai người sửa cùng Giao dịch offline | Mất chỉnh sửa | FR-15 Lịch sử sửa |
| Chi phí hạ tầng tăng theo lượt đọc | Hoá đơn tăng nhanh | NFR-4 cảnh báo chi phí; SM-C3 |
| Firestore là NoSQL nên báo cáo phức tạp (Kỳ tuỳ chỉnh tính lại, theo Người tạo, Dòng tách, báo cáo nâng cao) khó làm và tốn lượt đọc | Báo cáo chậm, chi phí tăng | Tính trên máy, bảng tổng hợp, phân trang; khi lớn chuyển báo cáo sang kho phân tích hoặc đổi backend (NFR-7, [addendum.md](addendum.md) §4, §5) |
| Phụ thuộc một nhà cung cấp hạ tầng | Chuyển đi tốn công | NFR-7 |
| **Trợ lý AI** | | |
| Chi phí AI vượt doanh thu (nhất là AI Ultra Plus không giới hạn) | Lỗ trên mỗi Hộ dùng nhiều | Ngưỡng sử dụng hợp lý (FR-40), đo SM-C4, hạn mức chỉnh từ xa, tạm tắt AI từ xa (NFR-4) |
| Trợ lý AI hiểu sai số tiền hoặc Danh mục | Sổ sai, mất niềm tin | Bắt buộc xác nhận (FR-39), đánh dấu trường tự suy ra, đo SM-7 |
| Gửi dữ liệu tài chính nhạy cảm tới nhà cung cấp AI nước ngoài | Vi phạm pháp lý | CR-9, đồng ý riêng, gửi dữ liệu tối thiểu |
| **Pháp lý** | | |
| Pháp lý dữ liệu nhạy cảm và chuyển dữ liệu ra nước ngoài | Phạt tới 5% doanh thu, mất uy tín | §7, tư vấn pháp lý trước P2 |

## 12. Câu hỏi mở

- **Q1.** Tên app và tên miền?
- **Q2.** Giá Premium và AI Ultra Plus theo tháng và theo năm? Có dùng thử miễn phí không?
- **Q3.** Gói Miễn phí cho bao nhiêu Quỹ chung? Giới hạn dung lượng ảnh hoá đơn là bao nhiêu?
- **Q4.** Gói trả phí có bao gồm Báo cáo nâng cao và Ngân sách nâng cao (FR-27) như tài liệu gốc không? Premium gồm những gì ngoài bỏ quảng cáo, không giới hạn Thành viên, không giới hạn Quỹ chung và 50 Lượt AI/ngày? AI Ultra Plus có Báo cáo nâng cao không?
- **Q5.** Hộ beta đang vượt giới hạn Gói Miễn phí (Thành viên, Quỹ chung, dung lượng ảnh) khi ra P3: tặng Premium một thời gian, hay giữ quyền vĩnh viễn? (Mặc định tạm ở §9.3.)
- **Q6.** Phí RevenueCat cho tài khoản cá nhân hiện là bao nhiêu? (Casso/SePay hoãn theo backlog.)
- **Q7.** Thời hạn xoá hoàn toàn dữ liệu sau khi Người dùng yêu cầu, và dữ liệu đã xoá còn nằm trong bản sao lưu (NFR-9) tối đa bao lâu? Cần chốt trước bước kiến trúc.
- **Q8.** Các câu hỏi mô hình dữ liệu cần chốt trước kiến trúc (Kỳ tuỳ chỉnh, Dòng tách, Giao dịch định kỳ, loại Tài khoản tiền mới, lưu ảnh, riêng tư Quỹ riêng, Gói đi theo người mua) — xem [addendum.md](addendum.md) §5.
- **Q9.** Trợ lý AI có cần trả lời câu hỏi về chi tiêu ("tháng này ăn uống hết bao nhiêu?") không, và nếu có thì từ giai đoạn nào?
- **Q10.** Ngưỡng sử dụng hợp lý của AI Ultra Plus là bao nhiêu Lượt AI/ngày, và "tạm chậm lại" khi vượt ngưỡng là gì cụ thể?
- **Q11.** Ngôn ngữ thứ ba là gì và khi nào?
- **Q12.** Ngưỡng tuổi của Thành viên trẻ em theo luật (mặc định dưới 16, FR-47) và hình thức đồng ý của cha mẹ/người giám hộ nào đủ giá trị pháp lý? Cần chốt trước beta công khai (CR-8).
- **Q13.** Đặt dữ liệu (Firestore) ở vùng nào — ví dụ `asia-southeast1` (Singapore) để độ trễ thấp với người dùng VN? Ảnh hưởng hồ sơ chuyển dữ liệu ra nước ngoài (CR-6) và độ trễ đồng bộ (NFR-2); xem [addendum.md](addendum.md) §5.

## 13. Danh sách giả định

Mỗi dòng tóm tắt một chỗ gắn `[ASSUMPTION]`; khi xác nhận hoặc sửa, sửa tại chỗ gốc trong tài liệu.

**Người dùng, hành trình, thuật ngữ**
- §2 — Phân khúc thương mại hoá là gia đình trẻ VN (kể cả gia đình có người nước ngoài); Tiền chính mặc định VND.
- §2.2 — Người dùng ngoài VN hoặc cần ngôn ngữ thứ ba không thuộc v1.
- §2.3 — Nhân vật và tình huống UJ-1…UJ-6 là minh hoạ.
- §3 — Người dùng thuộc được nhiều Hộ; Quỹ là phân bổ ảo, không gắn Tài khoản tiền; AI Ultra Plus gồm mọi quyền lợi Premium; Thành viên trẻ em là dưới 16 tuổi (Q12); nội dung Ngân sách nâng cao (Q4).

**Hộ, Thành viên, Quỹ**
- FR-3 — Chuyển qua lại giữa các Hộ, mỗi lúc chỉ xem một Hộ.
- FR-4 — Lời mời hết hạn sau 7 ngày.
- FR-5 — Người ghi không được quản lý Danh mục; Người ghi tạm khoá vẫn mua được Gói trả phí.
- FR-6 — Giao dịch của Thành viên đã rời được giữ.
- FR-47 — Chủ hộ đánh dấu Thành viên trẻ em khi mời hoặc trong cài đặt; Thành viên trẻ em không thấy quảng cáo, không dùng Trợ lý AI, không làm Chủ hộ.
- FR-12 — Danh mục đã ẩn vẫn hiện ở Giao dịch cũ và trong báo cáo.
- FR-13 — Lưu trữ Quỹ chung, Quỹ đã lưu trữ không tính vào giới hạn; riêng tư Quỹ riêng thực thi ở máy chủ trên mọi bề mặt; Quỹ chung vượt giới hạn chuyển chỉ đọc khi Hộ về Gói Miễn phí.

**Tài khoản tiền, Giao dịch, báo cáo**
- FR-8 — Có Giao dịch điều chỉnh số dư.
- FR-10 — Cách tính tài sản ròng.
- FR-11 — Lưu mã tiền tệ từ P1; quy đổi theo tỷ giá ngày Giao dịch, nguồn tỷ giá tự động, Chủ hộ sửa được.
- FR-14 — Xoá mềm khôi phục được trong 30 ngày.
- FR-15 — Lịch sử sửa là tính năng mới; quy tắc xung đột (giờ thiết bị, xoá thắng sửa, theo cả Giao dịch, giờ máy chủ khi đồng hồ chạy nhanh).
- FR-16 — Ghi từ Mẫu không quá 3 thao tác.
- FR-17 — Chỉ thiết bị của Thành viên được ghi sinh lần lặp.
- FR-19 — Giới hạn dung lượng ảnh là khác biệt Gói.
- FR-21 — Bản web ghi offline sau lần mở đầu có mạng; khoá bằng PIN trên web, giới hạn tính năng phụ thuộc nền tảng tới P3.
- FR-22 — Widget theo quyền Vai trò, không hiện số tiền khi khoá app bật.
- FR-23 — Ngân sách theo ngày bắt đầu Kỳ mới từ Kỳ kế tiếp.
- FR-25 — Lọc nhiều điều kiện lấy giao; hiện tổng của kết quả.
- FR-26 — Ngân sách sao từ Kỳ trước, không chuyển phần dư.
- FR-27 — Báo cáo nâng cao thuộc Gói trả phí (Q4).
- §4.8 — Thông báo nhắc (FR-28, FR-29) là tính năng mới, P2.

**Dữ liệu người dùng**
- FR-30 — Nhập lại cùng file không tạo trùng.
- FR-31 — Thời hạn xoá (Q7); Giao dịch của người đã xoá tài khoản đổi tên Người tạo thành "Thành viên cũ"; Chủ hộ xoá tài khoản không bị chặn, quyền Chủ hộ tự chuyển cho Người ghi vào Hộ sớm nhất nếu không chọn; rút lại đồng ý xử lý như xoá tài khoản.
- FR-49 — Khôi phục từ file xuất là tính năng mới, P2; luôn vào Hộ mới; không khôi phục Thành viên.
- §4.10 — Luồng làm quen (FR-32) là tính năng mới, P2.
- §4.15 — Website công khai (FR-48) thành yêu cầu.

**Gói trả phí và quảng cáo**
- FR-33 — Gói ở trạng thái chưa áp khi người mua chưa chọn Hộ; Hộ được áp hai Gói hưởng Gói cao hơn; nâng Gói có hiệu lực ngay, hạ Gói từ chu kỳ thanh toán sau; người mua bị đổi thành Người xem vẫn giữ Gói cho Hộ.
- FR-34 — Chủ hộ chọn từ 7 ngày trước hết hạn và đổi được; mặc định Người ghi vào Hộ sớm nhất giữ quyền ghi; ảnh mới bị chặn khi vượt dung lượng; Lượt AI về mức Miễn phí từ lần đặt lại kế tiếp.
- FR-35 — Định dạng quảng cáo (banner, toàn màn hình ngoài luồng ghi); không quảng cáo trên bản web.
- §5 — Quỹ riêng không giới hạn ở Gói Miễn phí; dung lượng ảnh và Báo cáo nâng cao theo Gói; AI Ultra Plus gồm mọi quyền lợi Premium.

**Trợ lý AI**
- FR-37 — Bộ cách viết số tiền đời thường; câu trả lời cho câu hỏi lại không tính Lượt AI.
- FR-39 — Giao dịch đề xuất chưa xử lý tự huỷ lúc 00:00 giờ VN.
- FR-40 — Hạn mức đặt lại 00:00 giờ VN; 1 tin nhắn hoặc 1 ảnh = 1 Lượt AI, kể cả tin ngoài chủ đề và ảnh không đọc được; AI Ultra Plus có ngưỡng sử dụng hợp lý (Q10).
- FR-41 — Học từ chỉnh sửa Danh mục; Tài khoản tiền mặc định là cái dùng gần nhất.
- FR-42 — Đồng ý riêng cho nhà cung cấp AI.
- §4.13 — Thời gian phản hồi AI; hỏi đáp chi tiêu ngoài phạm vi bản đầu (Q9).
- CR-9 — Lịch sử trò chuyện xoá sau 30 ngày.

**Ngôn ngữ**
- §4.14 — Thị trường vẫn là VN; ngôn ngữ theo từng Người dùng; giao diện chịu được chữ dài hơn 40%; quy tắc đủ hai ngôn ngữ áp dụng từ P2.
- FR-43 — P1 tiếng Việt hoàn chỉnh, tiếng Anh có thể chưa đủ, ngôn ngữ chưa hỗ trợ mặc định tiếng Việt; từ P2 mặc định tiếng Anh.
- FR-44 — Danh mục mặc định theo ngôn ngữ người tạo Hộ, không tự dịch.
- FR-45 — Cách hiểu dấu phân cách trong ô số tiền.
- FR-46 — Trợ lý AI song ngữ ngay khi ra mắt.
- CR-2 — Bản tiếng Việt của văn bản pháp lý có giá trị khi khác nhau.

**NFR, pháp lý**
- NFR-2, NFR-5, NFR-9, NFR-10, NFR-11 — các ngưỡng định lượng.
- CR-5 — Phạm vi nhật ký thao tác quản trị.
- CR-6, CR-7 — bắt buộc trước beta công khai; CR-8 — ngưỡng tuổi trẻ em (Q12).

**Lộ trình và chỉ số**
- §9.1 — Khung đa ngôn ngữ từ P1; không áp giới hạn Gói ở P1.
- §9.2 — Tiếng Anh hoàn chỉnh từ P2; chưa áp giới hạn Gói trong beta.
- §9.3 — Trợ lý AI ra ở P3; có thể chia P3 thành hai đợt; Hộ beta được tặng Premium 3 tháng rồi áp FR-34 (chờ Q5); tiêu chí hoàn thành P3.
- §9.4 — Casso/SePay vào backlog cùng đọc thông báo.
- §10 — Định nghĩa Hộ hoạt động; các ngưỡng SM-1…SM-4, SM-6…SM-8; ngưỡng 20% của SM-C2.
