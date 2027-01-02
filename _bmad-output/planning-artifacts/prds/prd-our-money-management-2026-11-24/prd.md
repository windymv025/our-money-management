---
title: OurMoney
status: final
created: 2026-11-24
updated: 2026-12-13
---

# PRD: OurMoney — Sổ chi tiêu chung cho gia đình
*Tên tạm — chờ chốt (xem Câu hỏi mở Q1).*

## 0. Mục đích tài liệu

PRD này dành cho chủ sản phẩm (anh Vương) và các bước tiếp theo: UX (`bmad-ux`), kiến trúc (`bmad-architecture`), chia epic/story (`bmad-create-epics-and-stories`). Tài liệu mô tả **sản phẩm làm gì và cho ai**. Lựa chọn công nghệ, mô hình dữ liệu và chiến lược đổi backend nằm ở [addendum.md](addendum.md), lấy từ [docs/tong-quan-ky-thuat.md](../../../../docs/tong-quan-ky-thuat.md).

Cách đọc:
- Thuật ngữ ở §3 được dùng đúng nguyên văn trong toàn bộ tài liệu.
- Tính năng nằm ở §4; yêu cầu chức năng được đánh số toàn cục từ FR-1 tới FR-79 (FR-69…FR-71, thêm 11/12/2026: nguồn quyền lợi Gói, mã ưu đãi, trang quản trị, nằm ở §4.11; FR-72…FR-79 là module Ăn uống, §4.19). Mã `F01…F27` trong ngoặc là mã gốc trong tài liệu kỹ thuật. FR-47…FR-57 được thêm sau nên nằm trong nhóm tính năng liên quan (ví dụ §4.2, §4.3, §4.5, §4.7, §4.9), không theo thứ tự số.
- FR không ghi giai đoạn thuộc P1. FR ghi `— P2` hoặc `— P3` ra mắt ở giai đoạn đó. Nhãn giai đoạn ở tiêu đề mục §4.x (ví dụ "§4.10 … — P2") áp cho mọi FR trong mục. Ý nào trong một FR chỉ áp dụng từ giai đoạn sau thì được ghi tại chỗ, ví dụ "(áp dụng từ P3)". Nhãn `— Miễn phí` (FR-11, FR-26) là nhãn giá — có ở mọi Gói — không phải nhãn giai đoạn. Danh sách đầy đủ theo giai đoạn ở §9.
- Chỗ suy ra mà chưa được xác nhận gắn `[ASSUMPTION]` và được liệt kê lại ở §13. Chỗ chủ sản phẩm cố ý đổi so với tài liệu kỹ thuật được ghi tại chỗ (ví dụ FR-11, FR-13, §4.13).
- Đầu vào: tài liệu kỹ thuật tổng quan (24/11/2026), bản trích xuất [extract-tong-quan-ky-thuat.md](extract-tong-quan-ky-thuat.md), nghiên cứu thị trường [research-landscape.md](research-landscape.md), so sánh tính năng với Money Manager [gap-money-manager.md](../../ux-designs/ux-our-money-management-2026-11-24/.working/gap-money-manager.md) (25/11/2026).
- **Quy tắc Money Manager** (quyết định của chủ sản phẩm, 25/11/2026): với tính năng OurMoney có chung với Money Manager, khi logic của OurMoney khác hành vi của Money Manager thì theo Money Manager. Thứ tự ưu tiên:
  1. Điều PRD đã ghi rõ thắng, kể cả các chỗ ghi "khác Money Manager có chủ đích" và danh sách "Không chép" ở [addendum.md](addendum.md) §11.
  2. Với chi tiết PRD chưa viết của một tính năng chung, theo Money Manager bản Android 4.13.3 (bản đã dùng để đối chiếu, [addendum.md](addendum.md) §11).
  3. Quy tắc này không quyết thay cho phần riêng của OurMoney mà Money Manager không có (Hộ, Vai trò, Tài khoản riêng, Gói, Trợ lý AI); khi có nghi ngờ thì hỏi chủ sản phẩm.

  Chỗ áp quy tắc này được ghi "(theo Money Manager)". "MM" trong thẻ `[ASSUMPTION: kiểm tra trên máy đang dùng MM]` là viết tắt của Money Manager.

## 1. Tầm nhìn

OurMoney là **một cuốn sổ chi tiêu chung cho cả hộ gia đình**. Vợ chồng — và sau này là con — cùng ghi vào một sổ, thấy cùng một con số trên mọi thiết bị trong vài giây, kể cả khi vừa ghi lúc mất mạng. Mỗi người có vai trò rõ ràng: người quản lý, người ghi, người chỉ xem.

Gia đình Việt hiện tiêu tiền qua nhiều ngân hàng, MoMo, ZaloPay và tiền mặt, nhưng mỗi người ghi trên một app riêng, trên máy riêng. Khoản chi chung phải ghi hai lần, chuyển khoản giữa các ví bị đếm trùng, cuối tháng không ai chắc con số nào đúng. OurMoney giải quyết đúng điểm đó: một sổ duy nhất, chuyển khoản nội bộ là một bản ghi, quỹ chung của nhà (như quỹ nhóm MoMo) cũng là một tài khoản trong sổ, đối chiếu thoải mái trên màn hình máy tính.

Ghi chép phải nhẹ như nhắn tin. Ngoài form nhập nhanh, OurMoney có **Trợ lý AI**: người dùng nhắn "vừa ăn sáng hết 20k" hoặc chụp hoá đơn, Trợ lý AI hiểu và đề xuất Giao dịch đã điền sẵn Danh mục, người dùng chỉ cần xác nhận.

Sản phẩm bắt đầu từ nhu cầu của chính gia đình tác giả (bỏ hẳn Money Manager của Realbyte). Sau đó sản phẩm mở beta và thương mại hoá theo mô hình miễn phí có quảng cáo vừa phải, cùng các **Gói trả phí** (Premium, AI Ultra Plus) áp cho cả Hộ — một người mua, cả nhà dùng. Điểm khác biệt cạnh tranh là **sổ chung có phân quyền và đồng bộ tức thì**, không phải tự động nhập Giao dịch. Đối thủ (Money Lover, MISA) đã có tính năng đọc thông báo ngân hàng, nên OurMoney đẩy tính năng đó xuống backlog.

### 1.1 Nguyên tắc sản phẩm

Các nguyên tắc dưới đây (lấy từ tài liệu kỹ thuật, mục 1, 2 và 15) là tiêu chí khi phải cắt phạm vi hoặc chọn giữa hai cách làm:

1. **Ra mắt nhanh để thử thị trường.** Khi phải chọn, ưu tiên đưa một giai đoạn ra sớm hơn là làm đủ tính năng. Tính năng không cần cho cổng của giai đoạn (§9) thì lùi sang giai đoạn sau.
   - **Ngoại lệ có chủ đích ở P1** (quyết định của chủ sản phẩm, 25/11/2026): P1 phát hành cho gia đình **một lần, khi đủ phạm vi**, gồm mọi tính năng ngang bằng Money Manager (§9.1), không chia nhiều bản. Lý do: ngang bằng Money Manager là điều kiện của SM-1. Chủ sản phẩm chấp nhận P1 ra chậm hơn nguyên tắc này đòi hỏi (rủi ro ở §11).
2. **Chi phí vận hành gần như bằng 0** ở giai đoạn đầu (NFR-4). Tính năng làm chi phí tăng theo số người dùng phải có nguồn bù (Gói trả phí hoặc quảng cáo).
3. **Không bao giờ đánh mất khả năng đổi backend** (NFR-7), kể cả để ra mắt nhanh hơn.
4. **Đồng bộ là giá trị cốt lõi và luôn miễn phí.** Money Manager thu phí đồng bộ mà vẫn bị chê. Ở OurMoney, sổ chung đồng bộ tức thì giữa các Thành viên có ở mọi Gói. Gói chỉ giới hạn số người, số Quỹ chung, dung lượng ảnh, Lượt AI, quảng cáo và Báo cáo nâng cao (FR-27, §5); không bao giờ giới hạn đồng bộ hay tính năng ghi chép cơ bản.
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
- **Gia đình / xã hội:** lo một đám cưới, thôi nôi hay đám tang mà vẫn biết đã chi bao nhiêu, ai mừng bao nhiêu, cuối cùng Thu trừ Chi còn bao nhiêu, và tra lại được khi đi đáp lễ (§4.17).
- **Chức năng:** biết số vàng nhà mình đang giữ đáng bao nhiêu tiền theo giá hôm nay, mà không phải tự tra giá rồi nhân tay (§4.18).
- **Sức khoẻ / gia đình:** cả nhà cùng biết hôm nay ăn gì, đi chợ mua gì, mỗi người đã ăn bao nhiêu kcal so với mục tiêu và cân nặng có theo kịp kế hoạch giảm cân không, mà không phải mở file Excel (§4.19).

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
  - **Bối cảnh:** Lan vừa thanh toán bằng quỹ nhóm MoMo của cả nhà (trong sổ là Quỹ chung "Quỹ chi tiêu nhà"), đang xuống hầm lấy xe, mất mạng.
  - **Điểm vào:** mở OurMoney đã ghim trên màn hình chính iPhone (bản web), nhập PIN.
  - **Diễn biến:** chạm Mẫu giao dịch "Đi chợ" (đã điền sẵn Danh mục và Tài khoản tiền "Quỹ chi tiêu nhà") → gõ `350000+42000` trong ô số tiền (phím `000` giúp gõ nhanh; ô hiểu theo đồng), ô tự cộng và hiện 392.000 ₫ → lưu.
  - **Cao trào:** Giao dịch hiện ngay trong sổ với dấu "chờ đồng bộ"; khi Lan lên khỏi hầm, dấu biến mất và Minh nhận được Giao dịch trên máy mình.
  - **Kết thúc:** Số dư "Quỹ chi tiêu nhà" cập nhật trên mọi thiết bị.
  - **Ngoại lệ:** Minh và Lan cùng sửa Giao dịch này lúc cả hai mất mạng → khi đồng bộ, bản sửa muộn hơn được giữ theo quy tắc của FR-15, Lịch sử sửa hiện cả hai phiên bản để Lan kiểm tra.

- **UJ-3. Minh đối chiếu cuối kỳ trên laptop.**
  - **Bối cảnh:** ngày 4, trước khi sang Kỳ mới; Minh mở sao kê Techcombank trên một tab, OurMoney bản web trên tab khác.
  - **Diễn biến:** lọc Giao dịch theo Tài khoản tiền Techcombank trong Kỳ → so từng dòng với sao kê → phát hiện thiếu khoản chuyển 2 triệu sang MoMo → ghi một Chuyển khoản nội bộ từ Techcombank sang MoMo kèm phí 3.300đ (FR-14) → mở thẻ tín dụng, so số phải trả với sao kê thẻ (gồm phần tháng này của khoản Trả góp tủ lạnh, đã trả 3/6) rồi bấm Trả từ Techcombank (FR-9, FR-53) → nạp 5 triệu từ Techcombank vào "Quỹ chi tiêu nhà" cho Kỳ mới (FR-13) → xem báo cáo theo Danh mục và theo Quỹ, thấy khoản chuyển đóng bảo hiểm tháng này được tính là Chi (FR-50), so Ngân sách với thực chi (FR-26).
  - **Cao trào:** Số dư Techcombank, MoMo và dư nợ thẻ trong app khớp với ngân hàng, ví và sao kê thẻ; tổng chi không bị đếm trùng khoản chuyển.
  - **Kết thúc:** Minh xuất CSV lưu trữ; Kỳ mới tự bắt đầu từ ngày 5.

- **UJ-4. Bin vào xem sổ miễn phí, bà ngoại cần ghi thì nhà mua Premium.** *(Diễn ra từ P3, khi giới hạn Gói được bật.)*
  - **Bối cảnh:** Hộ dùng Gói Miễn phí; Minh (Chủ hộ) và Lan (Người ghi) đã dùng hết 2 chỗ Thành viên được ghi. Minh muốn Bin xem chi tiêu để học quản lý tiền. Vài tháng sau, bà ngoại sang ở cùng và hay đi chợ giúp.
  - **Diễn biến:**
    - *Bin:* Minh mời Bin với Vai trò Người xem, đánh dấu Bin là Thành viên trẻ em và xác nhận đồng ý với tư cách cha mẹ (FR-47) → Bin vào ngay, không cần trả tiền (chỗ Người xem duy nhất của Gói Miễn phí) → Bin thấy sổ chung nhưng không thấy Tài khoản riêng của bố mẹ (chỉ thấy các khoản chuyển vào, ra mang nhãn "Tài khoản riêng"), không có nút ghi và không thấy quảng cáo.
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
  - **Diễn biến:** mở app → chạm Trợ lý AI → gõ "vừa mua đồ ăn sáng hết 20k" → Trợ lý AI trả về Giao dịch đề xuất: Chi 20.000đ, Danh mục "Ăn uống › Ăn sáng", Tài khoản tiền "Tiền mặt", hôm nay 7:40 → Lan chạm Xác nhận. Tối đó đi siêu thị về, Lan chụp hoá đơn dài 12 món → Trợ lý AI đề xuất một Giao dịch 1.284.000đ tách thành 3 Dòng tách (Thực phẩm, Đồ gia dụng, Đồ dùng cho Bin) → Lan đổi Tài khoản tiền sang MoMo rồi xác nhận.
  - **Cao trào:** hai Giao dịch nằm trong sổ, ảnh hoá đơn đính kèm sẵn; Minh thấy ngay trên máy mình.
  - **Kết thúc:** dòng nhỏ dưới ô nhắn báo "Hộ còn 47/50 lượt hôm nay".
  - **Ngoại lệ:** hết lượt trong ngày → Trợ lý AI báo hết lượt, mở sẵn form ghi tay, và giới thiệu Gói cao hơn. Mất mạng → Trợ lý AI báo cần mạng và mở form ghi tay.

- **UJ-7. Minh và Lan lo đám cưới em gái Lan.** *(Thêm 08/12/2026, §4.17.)*
  - **Bối cảnh:** ba tháng trước đám cưới, nhà dự chi 250 triệu; tiền đặt cọc nhà hàng, may áo dài, thuê xe đi từ nhiều Tài khoản tiền.
  - **Diễn biến:** Minh tạo Đám tiệc "Cưới Hà" (loại Cưới, ngày 20/03/2027, nhà hàng Hoa Sen, Ngân sách 250.000.000 ₫, khoản dự kiến: nhà hàng, trang trí, áo cưới) → mỗi lần chi, Lan chọn Đám tiệc "Cưới Hà" ở form Giao dịch → tải file Excel mẫu, điền 180 Khách mời từ danh sách mời, nhập vào Đám tiệc → tối đám cưới, hai vợ chồng bóc phong bì, dùng Thêm nhanh ghi Tiền mừng từng người → sáng hôm sau ghi hai khoản Thu "Tiền mừng": tiền mặt vào Tiền mặt, tiền khách chuyển vào Techcombank.
  - **Cao trào:** màn Đám tiệc hiện đã chi 236 triệu (dưới Ngân sách 14 triệu), Tiền mừng 268 triệu, Tổng (Thu − Chi) +32 triệu màu Thu; biểu đồ Chi theo Danh mục và Tiền mừng theo quan hệ.
  - **Kết thúc:** Báo cáo tháng 3 lọc "Không tính Đám tiệc" để xem chi tiêu thường ngày; Minh xuất Đám tiệc ra Excel gửi bố mẹ.
  - **Ngoại lệ:** tổng Tiền mừng theo danh sách lệch tiền đã ghi sổ → màn Đám tiệc báo số chênh và cho "Ghi phần chênh vào sổ"; sáu tháng sau bạn của Hà mời cưới → Lan tra cứu Khách mời để biết bạn đó đã mừng bao nhiêu.

- **UJ-8. Minh và Lan cùng giảm cân.** *(Thêm 13/12/2026, §4.19.)*
  - **Bối cảnh:** Minh và Lan đã lên thực đơn 7 tuần trong một file Excel: danh sách thực phẩm, thực đơn từng bữa, hồ sơ và nhật ký cân của mỗi người; mỗi tối mở file xem mai ăn gì, đi chợ mua gì.
  - **Diễn biến:** Minh (Chủ hộ) bật Ăn uống, đọc và đồng ý màn dữ liệu sức khoẻ → nhập file Excel, gắn sheet của mình với hồ sơ của Minh, sheet của Lan với Thành viên Lan (Lan đã đồng ý), xem trước 2 dòng lỗi món chưa có rồi nhập → tab Hôm nay hiện bữa trưa của cả nhà, Minh chạm "Cơm gạo lứt" đánh dấu Đã ăn, đổi ức gà từ 1 thành 1,5 phần, thêm một ly trà sữa phát sinh → thẻ của Minh chuyển "Vượt mục tiêu" → tối, Lan mở Đi chợ "Tối nay + Sáng·Trưa·Phụ mai", gửi danh sách qua Zalo cho Minh đang ở siêu thị → Minh đánh dấu "Đã mua" từng món, Lan thấy dấu hiện trên máy mình.
  - **Cao trào:** sáng thứ Hai Lan ghi cân nặng; tab Cá nhân hiện điểm mới nằm dưới đường kế hoạch, bảng 7 tuần ghi tuần 2 "Còn dư 1.200 kcal", thâm hụt luỹ kế đủ so với kế hoạch.
  - **Kết thúc:** Minh nhờ Claude trên claude.ai lên thực đơn 3 ngày tới cho Lan đúng mục tiêu, chỉ dùng thực phẩm nhà có; trong app Lan xem từng ngày sát mục tiêu rồi chạm Áp dụng.
  - **Ngoại lệ:** mất mạng ở siêu thị → dấu "Đã mua" vẫn ghi, lên máy Lan khi có mạng; nhập lại file Excel đã sửa → chỉ thêm dòng mới, không trùng; mục tiêu thấp hơn mức an toàn → hồ sơ báo đã áp mức tối thiểu và thời gian thực tế dài hơn.

## 3. Thuật ngữ

- **Người dùng** — một người có tài khoản đăng nhập OurMoney. Có thể thuộc nhiều Hộ. `[ASSUMPTION]`
- **Hộ** — một sổ chung khép kín. Mọi dữ liệu tài chính thuộc về đúng một Hộ. Một Hộ có 1 Chủ hộ và tại mỗi thời điểm ở một Gói: Gói Miễn phí, hoặc Gói trả phí do một Thành viên áp cho Hộ.
- **Thành viên** — Người dùng thuộc một Hộ, mang đúng một Vai trò trong Hộ đó.
- **Vai trò** — quyền của Thành viên trong Hộ, một trong ba:
  - **Chủ hộ** (owner) — toàn quyền: quản lý Tài khoản tiền (kể cả Quỹ chung), Danh mục, Thành viên; mua Gói trả phí.
  - **Người ghi** (editor) — đọc và ghi Giao dịch, tạo Tài khoản riêng của mình, mua Gói trả phí; không quản lý Tài khoản tiền, Quỹ chung, Danh mục hay Thành viên.
  - **Người xem** (viewer) — chỉ đọc.
- **Người ghi tạm khoá** — Người ghi vẫn giữ Vai trò Người ghi nhưng tạm chỉ được đọc, vì Hộ đã về Gói Miễn phí và có nhiều Người ghi hơn giới hạn (FR-34). Không chiếm chỗ Người xem. Có lại quyền ghi khi Hộ có Gói trả phí trở lại hoặc khi Chủ hộ chọn người đó giữ quyền ghi.
- **Thành viên được ghi** — Chủ hộ và các Người ghi đang có quyền ghi (không gồm Người ghi tạm khoá).
- **Thành viên trẻ em** — Thành viên được Chủ hộ đánh dấu là dưới 16 tuổi (FR-47). `[ASSUMPTION: ngưỡng tuổi — Q12]`
- **Người tạo** — Thành viên đã tạo một Giao dịch (Chủ hộ hoặc Người ghi). Khác với Vai trò Người ghi.
- **Lời mời** — link hoặc mã để một người tham gia Hộ với Vai trò định sẵn; có hạn dùng.
- **Tài khoản tiền** — nơi tiền nằm: tiền mặt, tài khoản ngân hàng, thẻ ghi nợ, ví điện tử, Quỹ, thẻ tín dụng, thấu chi, khoản vay, khoản tiết kiệm, khoản đầu tư, bảo hiểm, bất động sản, khoản cho mượn/đi mượn, vàng (FR-7, FR-9, FR-10, FR-13, FR-66). Có tiền tệ, số dư ban đầu, thuộc một nhóm, và có thể được loại khỏi tổng (FR-7). *Khác với tài khoản đăng nhập của Người dùng.*
- **Số dư** — số dư ban đầu cộng mọi Giao dịch liên quan, theo tiền tệ của Tài khoản tiền đó; luôn được tính, không nhập tay.
- **Tính vào tổng** — tuỳ chọn của một Tài khoản tiền: tắt thì Số dư của nó không cộng vào tổng tài sản, tổng nợ, tài sản ròng (FR-7).
- **Tài khoản tiền thanh toán** — Tài khoản tiền dùng để trả một thẻ tín dụng (FR-9).
- **Chu kỳ sao kê** — khoảng giữa hai ngày chốt sao kê của một thẻ tín dụng (FR-9). Khác với Kỳ của Hộ.
- **Tài khoản chung** — Tài khoản tiền mọi Thành viên thấy; Chủ hộ quản lý.
- **Tài khoản riêng** — Tài khoản tiền của một Thành viên (chủ tài khoản), thuộc mọi loại thường (tiền mặt, ngân hàng, ví điện tử, tiết kiệm, đầu tư, Quỹ…), xếp nhóm như Tài khoản chung. Chỉ chủ tài khoản thấy tên, Số dư và Thu/Chi ghi trong đó. Thành viên khác, kể cả Chủ hộ, chỉ thấy các Chuyển khoản nội bộ vào hoặc ra, mang nhãn "Tài khoản riêng" không tên. (Vuong, 31/12/2026: thay "Quỹ riêng", trước đó chỉ thuộc loại Quỹ. "Chủ Quỹ" trong tài liệu này nghĩa là chủ tài khoản riêng.)
- **Quỹ** — một loại của Tài khoản tiền: tiền để dành cho một mục đích, như quỹ nhóm MoMo (ví dụ "Quỹ chi tiêu nhà", "Quỹ du lịch"). Nạp, chi, rút và Số dư của Quỹ tính như mọi Tài khoản tiền (FR-7, FR-13). Giao dịch không có trường Quỹ: Quỹ của một Giao dịch chính là Tài khoản tiền của nó. **Quỹ chung** là Quỹ mọi Thành viên thấy.
- **Danh mục** — phân loại Thu hoặc Chi, có thể có danh mục con.
- **Giao dịch** — một bản ghi tiền vào/ra, gồm ba loại:
  - **Thu**, **Chi** — gắn một Tài khoản tiền (có thể là một Quỹ) và một Danh mục. Số tiền có thể âm để ghi hoàn tiền (FR-14).
  - **Chuyển khoản nội bộ** — một bản ghi duy nhất từ Tài khoản tiền này sang Tài khoản tiền khác trong cùng Hộ, có thể kèm phí; không có Danh mục. Nạp vào, rút ra khỏi Quỹ đều là Chuyển khoản nội bộ. Khi hai Tài khoản tiền khác tiền tệ, Chuyển khoản lưu số tiền nguồn, tỷ giá và số tiền đích (FR-11). Không tính là Thu hay Chi, **trừ một ngoại lệ**: chuyển vào Tài khoản tiền đã bật Chuyển khoản tính như Chi được tính là Chi trong báo cáo (FR-50).
- **Chuyển khoản tính như Chi** — tuỳ chọn của Tài khoản tiền loại tiết kiệm, bảo hiểm, đầu tư, khoản vay: Chuyển khoản nội bộ vào nó được tính là Chi (FR-50).
- **Giao dịch điều chỉnh** — Giao dịch hệ thống tạo khi Chủ hộ nhập số dư thực tế của một Tài khoản tiền (FR-8).
- **Dòng tách** — một phần của Giao dịch Thu hoặc Chi đã tách, mỗi dòng có Danh mục của nó; tổng các Dòng tách bằng số tiền Giao dịch.
- **Giao dịch định kỳ** — quy tắc lặp sinh ra Giao dịch theo mỗi N ngày/tuần/tháng/năm (FR-17).
- **Trả góp** — một khoản Chi trên thẻ tín dụng được ghi đủ số tiền vào ngày mua và trả dần trong n tháng; app chỉ theo dõi đã trả x/n và số còn lại (FR-53).
- **Mẫu giao dịch** — Giao dịch điền sẵn để ghi nhanh.
- **Ghi chú theo ngày** — ghi chú gắn với một ngày trong sổ, không phải Giao dịch, không có số tiền (FR-55). Khác với ô ghi chú của một Giao dịch.
- **Tag** — nhãn tự do gắn vào Giao dịch để tìm và lọc (FR-14, FR-25).
- **Đám tiệc** — một dịp Hộ tổ chức (cưới, đám hỏi, sinh nhật, đầy tháng/thôi nôi, tân gia, tang lễ…), có Ngân sách dự kiến, Khách mời và các Giao dịch Thu/Chi gắn với nó (FR-62). Không phải Giao dịch, không phải Ngân sách theo Kỳ (FR-26).
- **Khách mời** — một người (hoặc một gia đình) được ghi trong danh sách của một Đám tiệc, kèm quan hệ, Tiền mừng, số người đi cùng (FR-64). Không phải Thành viên, không phải Giao dịch.
- **Tiền mừng** — tiền Khách mời mừng (hoặc phúng viếng) Hộ ở một Đám tiệc. Ghi theo từng Khách mời trong danh sách; vào sổ bằng khoản Thu gắn Đám tiệc (FR-64).
- **Kỳ** — khoảng thời gian báo cáo của Hộ, bắt đầu từ ngày do Hộ chọn (mặc định ngày 1). Tuần trong báo cáo bắt đầu từ ngày đầu tuần do Hộ chọn (FR-23).
- **Chuyển số dư sang Kỳ sau (Carry-over)** — cài đặt của Hộ: số Còn lại cuối Kỳ hiện thành dòng đầu Kỳ kế tiếp trên các cách xem sổ (FR-54). Miễn phí, P1.
- **Ngân sách** — hạn mức chi theo Danh mục trong một Kỳ (FR-26).
- **Ngân sách nâng cao** — phần mở rộng của Ngân sách (FR-27): **Chuyển Ngân sách dư/vượt** sang Kỳ sau (khác Carry-over ở FR-54), Ngân sách theo Quỹ (theo Tài khoản tiền loại Quỹ), so sánh Ngân sách qua nhiều Kỳ. `[ASSUMPTION: nội dung — Q4]`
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
- **Tiền tệ phụ** — ngoại tệ Hộ dùng bên cạnh Tiền chính, có tỷ giá quy đổi về Tiền chính (FR-11). Mỗi tiền tệ có số chữ số thập phân của nó (VND: không có).
- **Loại vàng** — một loại vàng, có tên (ví dụ "SJC miếng", "Nhẫn 9999"), đơn vị (chỉ, lượng/cây, gram) và giá quy đổi; app dùng nó như một tiền tệ: số lượng vàng ghi như số tiền theo đơn vị của nó (FR-66, FR-67). Có hai loại: **Loại vàng của Hộ** — Chủ hộ tạo, cả Hộ thấy, dùng cho Tài khoản vàng và Tài khoản riêng bằng vàng; **Loại vàng riêng** — một Thành viên tạo cho Tài khoản riêng bằng vàng của chính mình, chỉ người đó thấy (FR-66, FR-13).
- **Tài khoản vàng** — Tài khoản tiền loại Vàng: giữ một số lượng của một Loại vàng; hiện số lượng và giá trị quy đổi (FR-66). Thuộc sổ chung; vàng riêng của một Thành viên là **Tài khoản riêng bằng vàng** (FR-66, FR-13).
- **Giá quy đổi** — số Tiền chính cho 1 đơn vị của một Loại vàng; là tỷ giá hiện hành của Loại vàng đó (FR-67).
- **Giá thị trường** — giá vàng và tỷ giá app lấy tự động từ nguồn công khai; chỉ là gợi ý cho tới khi Chủ hộ áp dụng (FR-68).
- **Ngôn ngữ giao diện** — ngôn ngữ app hiển thị cho một Người dùng (tiếng Việt hoặc tiếng Anh). Thuộc về Người dùng, không thuộc về Hộ.
- **Ăn uống** — module theo dõi thực đơn, kcal và kế hoạch giảm cân của người trong Hộ (§4.19). Chủ hộ bật cho cả Hộ. Dữ liệu Ăn uống không phải dữ liệu sổ.
- **Hồ sơ ăn uống** — thông tin cơ thể và mục tiêu của một người trong Hộ (một Thành viên, hoặc một người không dùng app), từ đó app tính mục tiêu kcal mỗi ngày (FR-73).
- **Thực phẩm** — một thực phẩm hay món ăn trong danh sách chung của Hộ, có đơn vị, gram mỗi đơn vị và dinh dưỡng trên 100 g (FR-74).
- **Thực đơn** — các món theo người, ngày và bữa; mỗi món là một Thực phẩm với số lượng và trạng thái Đã ăn / Không ăn / chưa đánh dấu (FR-75).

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
Người dùng có thể tạo Hộ, trở thành Chủ hộ, chọn ngày bắt đầu Kỳ và Tiền chính của Hộ (mặc định VND, FR-11).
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

| Vai trò | Đọc sổ | Ghi Giao dịch | Quản lý Tài khoản tiền (kể cả Quỹ chung), Danh mục | Tạo, sửa Tài khoản riêng của mình | Mời, xoá Thành viên | Mua Gói trả phí |
| --- | --- | --- | --- | --- | --- | --- |
| Chủ hộ | Có | Có | Có | Có | Có | Có |
| Người ghi | Có | Có | Không | Có | Không | Có |
| Người ghi tạm khoá | Có | Không | Không | Không | Không | Có |
| Người xem | Có | Không | Không | Không | Không | Không |

- Thao tác vượt quyền bị từ chối ở máy chủ kể cả khi giao diện bị can thiệp.
- Người ngoài Hộ không đọc được bất kỳ dữ liệu nào của Hộ.
- "Đọc sổ" tuân theo quy tắc riêng tư của Tài khoản riêng (FR-13), cũng được thực thi ở máy chủ.
- `[ASSUMPTION: Người ghi được tạo/sửa Danh mục? — mặc định Không, theo bảng]`
- `[ASSUMPTION: Người ghi tạm khoá vẫn mua được Gói trả phí; mua xong thì Hộ có Gói và người đó có lại quyền ghi]`

#### FR-6: Quản lý vòng đời Thành viên
Chủ hộ có thể đổi Vai trò, xoá Thành viên, và chuyển quyền Chủ hộ cho Thành viên khác; Thành viên có thể tự rời Hộ.
- (Áp dụng từ P3) Đổi một Người xem thành Người ghi tuân theo cùng giới hạn Gói như FR-4.
- Chủ hộ phải chuyển quyền trước khi rời Hộ; nếu Hộ chỉ còn 1 người, rời Hộ đồng nghĩa với xoá Hộ (FR-31).
- Người mua Gói trả phí đang áp cho Hộ rời Hộ hoặc bị xoá khỏi Hộ → Hộ mất Gói ngay (FR-33, FR-34). App báo trước điều này cho người mua khi họ rời Hộ, và cho Chủ hộ khi xoá Thành viên là người mua Gói.
- Giao dịch do Thành viên đã rời/bị xoá tạo vẫn giữ nguyên và vẫn hiện tên Người tạo. `[ASSUMPTION]`
- Tài khoản riêng của Thành viên rời Hộ hoặc bị xoá khỏi Hộ bị **xoá hẳn**, không chuyển cho ai (quyết định ở bước kiến trúc, 26/11/2026, AD-3):
  - Tên, Số dư và mọi Thu/Chi ghi trong Quỹ đó bị xoá khỏi máy chủ; không ai, kể cả Chủ hộ hay chính người đã rời, xem hoặc khôi phục được. Người rời Hộ muốn giữ thì xuất file trước khi rời (FR-31); app nhắc điều này trên màn hình xác nhận rời Hộ.
  - Không ghi được Giao dịch mới vào hay ra khỏi Quỹ đó.
  - Các Chuyển khoản nội bộ vào hoặc ra khỏi Quỹ đó vẫn ở lại sổ, vẫn tính vào Số dư của Tài khoản tiền phía bên kia, và phía Quỹ vẫn hiện "Tài khoản riêng" như mọi Tài khoản riêng của người khác (FR-13).
  - Vào lại Hộ sau đó là một lần vào mới: Tài khoản riêng cũ không quay lại.

#### FR-47: Thành viên trẻ em — P2
Chủ hộ có thể đánh dấu một Thành viên (khi tạo Lời mời, hoặc sau đó trong cài đặt Hộ) là Thành viên trẻ em. Chỉ Chủ hộ sửa được dấu này. `[ASSUMPTION: cách đánh dấu; ngưỡng dưới 16 tuổi — Q12]` Realizes UJ-4.
- Lời mời cho Thành viên trẻ em chỉ dùng được sau khi Chủ hộ xác nhận một trong hai: mình là cha mẹ/người giám hộ, hoặc đã có sự đồng ý của cha mẹ/người giám hộ. Bằng chứng đồng ý được lưu (ai, lúc nào, phiên bản điều khoản) (CR-8).
- Khi lên P2, Chủ hộ của Hộ tạo ở P1 được nhắc rà soát và đánh dấu Thành viên trẻ em đã có trong Hộ.
- Thành viên trẻ em không bao giờ thấy quảng cáo (FR-35, từ P3), không dùng Trợ lý AI, và không nhận được quyền Chủ hộ. `[ASSUMPTION]`

### 4.3 Tài khoản tiền

**Mô tả:** Chủ hộ khai báo nơi tiền nằm: tiền mặt, ngân hàng, thẻ ghi nợ, ví, Quỹ, thẻ tín dụng, thấu chi, tiết kiệm, đầu tư, bảo hiểm, khoản vay, bất động sản. Số dư luôn tính từ Giao dịch. Cách tổ chức và xem Tài khoản tiền theo Money Manager. Realizes UJ-1, UJ-2, UJ-3.

#### FR-7: Quản lý Tài khoản tiền (F03)
Chủ hộ có thể tạo, sửa, ẩn, xoá Tài khoản tiền loại tiền mặt, ngân hàng, thẻ ghi nợ, ví điện tử, Quỹ (FR-13), thẻ tín dụng (FR-9), các loại ở FR-10 và vàng (FR-66), với tiền tệ (FR-11) và số dư ban đầu. Riêng Tài khoản riêng do chủ Quỹ tạo và quản lý (FR-5, FR-13).
- Số dư mỗi Tài khoản tiền = số dư ban đầu + Thu − Chi ± Chuyển khoản nội bộ (phí chuyển khoản là một khoản Chi, FR-14), tính theo tiền tệ của Tài khoản tiền đó.
- **Thẻ ghi nợ:** Tài khoản tiền loại thẻ ghi nợ gắn với một Tài khoản tiền ngân hàng (tài khoản liên kết) và trừ tiền như tài khoản liên kết đó: Chi bằng thẻ ghi nợ làm giảm Số dư của tài khoản liên kết, còn Giao dịch vẫn mang tên thẻ để lọc và xem. (Theo Money Manager.) `[ASSUMPTION: cách thẻ ghi nợ trừ vào tài khoản liên kết — kiểm tra trên máy đang dùng MM]`
- **Nhóm:** mỗi Tài khoản tiền thuộc một nhóm (mặc định theo loại: Tiền mặt, Ngân hàng, Thẻ, Tiết kiệm…); Chủ hộ tạo, đổi tên nhóm và chuyển Tài khoản tiền giữa các nhóm. Mỗi Người dùng thu gọn hoặc mở rộng được từng nhóm trên màn của mình. (Theo Money Manager.)
- **Đổi loại sau khi tạo** (Vuong, 30/12/2026; theo Money Manager): Chủ hộ đổi được loại của Tài khoản tiền chung giữa các loại thường (tiền mặt, ngân hàng, ví điện tử, Quỹ chung, tiết kiệm, đầu tư, vay nợ, tài sản…); Số dư và Giao dịch giữ nguyên. Tài khoản riêng đổi loại như vậy bởi chủ của nó (Vuong, 31/12/2026). Thẻ ghi nợ, thẻ tín dụng, vàng và tài khoản ngân hàng đang gắn thẻ ghi nợ giữ loại cũ. Khi nhập file, tài khoản mới vào nhóm mặc định của loại; app tạo nhóm đó nếu Hộ chưa có.
- **Chuyển thành Tài khoản riêng** (Vuong, 30/12/2026): Chủ hộ chuyển được một Tài khoản tiền chung thuộc các loại thường ở trên thành Tài khoản riêng của chính mình (cần mạng).
  - Tài khoản riêng mới giữ tên, loại, nhóm, tiền tệ, số dư ban đầu và mọi Thu/Chi, kể cả khoản cũ và khoản trong Thùng rác, cùng ảnh và Lịch sử sửa. Từ đó người khác không thấy chúng nữa (FR-13), nên báo cáo của họ đổi, kể cả các Kỳ đã qua; hộp thoại xác nhận nói rõ điều này.
  - Chuyển khoản với Tài khoản tiền chung ở lại sổ chung, phía Quỹ ghi "Tài khoản riêng". Mẫu và Giao dịch định kỳ dùng tài khoản đó theo Quỹ sang phần riêng.
  - Không chuyển được thẻ, vàng, tài khoản đang gắn thẻ ghi nợ hoặc trả cho thẻ tín dụng, và tài khoản đang bật "Chuyển khoản tính như Chi". Chưa có chiều ngược lại.
- **Thứ tự:** Chủ hộ sắp xếp thứ tự Tài khoản tiền trong nhóm và thứ tự các nhóm; mọi Thành viên thấy cùng thứ tự.
- **Tính vào tổng:** mỗi Tài khoản tiền có tuỳ chọn "Tính vào tổng" (mặc định bật). Khi tắt (ví dụ tiền gửi có kỳ hạn), Số dư của nó không cộng vào tổng tài sản, tổng nợ và tài sản ròng (FR-10), nhưng Giao dịch của nó vẫn hiện trong sổ và vẫn tính trong báo cáo Thu/Chi (FR-24, FR-25). (Theo Money Manager.)
- **Ẩn:** Tài khoản tiền đã ẩn không hiện khi ghi Giao dịch mới; Giao dịch của nó vẫn ở lại, báo cáo lịch sử vẫn đúng.
- **Xoá và khôi phục:** Chủ hộ xoá được Tài khoản tiền và khôi phục Tài khoản tiền đã xoá từ danh sách "Tài khoản tiền đã xoá". Xoá cần xác nhận và nói rõ số Giao dịch bị ảnh hưởng. `[ASSUMPTION: như Money Manager, Thu/Chi của Tài khoản tiền đã xoá không hiện trong sổ và báo cáo cho tới khi khôi phục; khôi phục không giới hạn thời gian — kiểm tra trên máy đang dùng MM]`
  - Chuyển khoản nội bộ giữa Tài khoản tiền bị xoá và một Tài khoản tiền còn dùng (kể cả lần Trả thẻ tín dụng, FR-9) vẫn hiện ở phía còn dùng và vẫn tính vào Số dư của nó, để Số dư các Tài khoản tiền khác không đổi khi xoá. Màn xác nhận xoá liệt kê các Tài khoản tiền khác có Chuyển khoản với Tài khoản tiền bị xoá. `[ASSUMPTION: kiểm tra trên máy đang dùng MM]`
  - **Xoá vĩnh viễn** (Vuong, 30/12/2026): từ danh sách "Tài khoản tiền đã xoá", người khôi phục được cũng xoá vĩnh viễn được, sau khi xác nhận; cần mạng, không khôi phục được. Thu/Chi của Tài khoản tiền đó bị xoá hẳn cùng ảnh và lịch sử sửa. Chuyển khoản với Tài khoản tiền khác ở lại để Số dư của chúng không đổi. Xoá vĩnh viễn một ngân hàng thì xoá luôn các thẻ ghi nợ đã xoá gắn với nó.
- **Chi tiết Tài khoản tiền:** mọi Thành viên xem được một Tài khoản tiền theo ngày, tháng hoặc năm: Giao dịch, tổng tiền vào, tổng tiền ra và Số dư cuối mỗi khoảng — trừ Tài khoản riêng của người khác (FR-13).

#### FR-8: Điều chỉnh số dư
Chủ hộ có thể nhập số dư thực tế của một Tài khoản tiền; hệ thống tạo một Giao dịch điều chỉnh bằng chênh lệch. `[ASSUMPTION: cần cho đối chiếu UJ-3; tương đương tính năng của Money Manager]`
- Giao dịch điều chỉnh được đánh dấu riêng và có thể loại khỏi báo cáo Thu/Chi.

#### FR-9: Thẻ tín dụng (F22)
Chủ hộ có thể khai báo cho thẻ tín dụng: Tài khoản tiền thanh toán (tài khoản dùng để trả thẻ), ngày chốt sao kê và ngày thanh toán. (Theo Money Manager.)
- Thẻ hiện hai con số:
  - **Dư nợ** = tổng Chi trên thẻ chưa trả, gồm **đủ số tiền** của các khoản Trả góp (FR-53) ngay từ ngày mua; tức là Số dư của thẻ đổi dấu.
  - **Số phải trả** của chu kỳ sao kê đã chốt gần nhất = Chi trong chu kỳ đó **không tính các khoản có Trả góp**, cộng phần Trả góp đến hạn trong chu kỳ đó, trừ phần đã trả. Mỗi khoản Chi chỉ vào số phải trả một lần: hoặc cả khoản, hoặc từng phần Trả góp, không bao giờ cả hai. `[ASSUMPTION: cách tính số phải trả khi có Trả góp — kiểm tra trên máy đang dùng MM]`
  - Ví dụ: chu kỳ sao kê chốt ngày 20. Ngày 15/3 mua tủ lạnh 12.000.000đ trả góp 6 tháng và ăn tối 500.000đ, cùng bằng thẻ. Báo cáo Chi tháng 3 có đủ 12.500.000đ; dư nợ 12.500.000đ; số phải trả của chu kỳ chốt 20/3 là 500.000đ + 2.000.000đ = 2.500.000đ, và khoản Trả góp hiện đã trả 1/6, còn lại 10.000.000đ. Trả 2.500.000đ từ Tài khoản tiền thanh toán thì dư nợ còn 10.000.000đ.
- Khoản chi bằng thẻ là Chi tại thời điểm chi (vào báo cáo theo ngày chi), không phải lúc trả thẻ — kể cả khoản Trả góp, được ghi đủ số tiền vào ngày mua (FR-53).
- Nút **Trả** tạo một Chuyển khoản nội bộ từ Tài khoản tiền thanh toán sang thẻ, số tiền điền sẵn bằng số phải trả và sửa được. Trả sớm trước ngày thanh toán, trả một phần hoặc trả nhiều lần đều được; mỗi lần trả làm giảm dư nợ và số phải trả.
- Ngày chốt sao kê hoặc ngày thanh toán là 29–31 mà tháng không có ngày đó thì dùng ngày cuối tháng (cùng quy tắc FR-17).

#### FR-10: Vay nợ và tài sản (F23)
Chủ hộ có thể tạo Tài khoản tiền loại khoản vay, thấu chi, tiết kiệm, đầu tư, bảo hiểm, bất động sản, cho mượn/đi mượn; mọi Thành viên xem được biểu đồ xu hướng tài sản ròng theo thời gian. (Theo Money Manager.)
- **Thấu chi:** tài khoản ngân hàng được phép âm; Số dư âm là nợ. **Bất động sản:** tài sản như nhà, đất, xe; giá trị do Chủ hộ cập nhật bằng Giao dịch điều chỉnh (FR-8). `[ASSUMPTION: hai loại này hành xử như nhóm Overdrafts và tài sản khác của Money Manager — kiểm tra trên máy đang dùng MM]`
- Tài sản ròng = tổng Số dư mọi Tài khoản tiền đang "Tính vào tổng" (FR-7), trong đó khoản vay, khoản đi mượn, thấu chi đang âm và dư nợ thẻ tín dụng tính là số âm; biểu đồ có một điểm cho mỗi Kỳ, cùng đường tổng tài sản và tổng nợ. `[ASSUMPTION]`
- Số dư bằng Tiền tệ phụ được quy đổi về Tiền chính theo quy tắc của FR-11 (tỷ giá đã lưu của từng Giao dịch). Riêng Tài khoản vàng và Tài khoản riêng bằng vàng (FR-66) tính theo giá trị quy đổi hiện hành (FR-67); Tài khoản riêng bằng vàng chỉ vào tổng của chủ Quỹ (FR-13).
- Tài sản ròng mỗi Thành viên thấy chỉ gồm Tài khoản riêng của chính họ, không gồm Tài khoản riêng của người khác (FR-13), nên có thể khác nhau giữa các Thành viên.
- Tài khoản tiền loại đầu tư chỉ ghi số tiền bỏ vào, rút ra và giá trị do Chủ hộ cập nhật bằng Giao dịch điều chỉnh (FR-8); OurMoney không theo dõi giá thị trường hay danh mục đầu tư (§8).
- Tài khoản tiền loại tiết kiệm, đầu tư, bảo hiểm, khoản vay có tuỳ chọn Chuyển khoản tính như Chi (FR-50).

#### FR-50: Chuyển khoản tính như Chi
Với từng Tài khoản tiền loại tiết kiệm, bảo hiểm, đầu tư hoặc khoản vay, Chủ hộ có thể bật tuỳ chọn "Chuyển khoản tính như Chi" (mặc định tắt). Khi bật, mọi Chuyển khoản nội bộ **vào** Tài khoản tiền đó được tính là Chi trong báo cáo (FR-24) và trong tổng Thu/Chi của sổ (FR-25). Đây là **ngoại lệ có chủ đích** với quy tắc "Chuyển khoản nội bộ không tính là Thu hay Chi" (§3), theo Money Manager: đóng bảo hiểm, gửi tiết kiệm hay trả nợ vay được xem là tiền đã chi của tháng.
- Giao dịch vẫn là một Chuyển khoản nội bộ: không có Danh mục, Số dư hai Tài khoản tiền tính như mọi Chuyển khoản.
- Trong báo cáo theo Tài khoản tiền và theo Quỹ (FR-24), khoản Chi này thuộc Tài khoản tiền nguồn (ví dụ đóng bảo hiểm từ "Quỹ chi tiêu nhà" là Chi của Quỹ đó), nên tổng các dòng của báo cáo theo Tài khoản tiền bằng tổng Chi của sổ. `[ASSUMPTION]`
- Bật hay tắt tuỳ chọn áp cho cả Chuyển khoản cũ lẫn mới; báo cáo được tính lại. `[ASSUMPTION]`
- Chuyển khoản **ra** khỏi Tài khoản tiền đó (rút tiết kiệm, nhận tiền bảo hiểm) vẫn là Chuyển khoản nội bộ, không tính là Thu. `[ASSUMPTION: kiểm tra trên máy đang dùng MM]`
- Cách khoản này hiện trong báo cáo theo Danh mục: một dòng riêng mang tên Tài khoản tiền đích. `[ASSUMPTION: kiểm tra trên máy đang dùng MM]` Khoản này không vào Ngân sách theo Danh mục (FR-26) vì không có Danh mục. `[ASSUMPTION]`

#### FR-11: Đa tiền tệ (F27) — Miễn phí
Chủ hộ có thể thêm Tiền tệ phụ và tạo Tài khoản tiền bằng Tiền tệ phụ; báo cáo quy đổi về Tiền chính của Hộ. Có ở mọi Gói — đổi so với tài liệu kỹ thuật (vốn xếp đa tiền tệ vào Premium) theo quyết định của chủ sản phẩm; có từ P1 như Money Manager.
- Mọi số tiền được lưu kèm mã tiền tệ. `[ASSUMPTION: giải quyết mâu thuẫn "amount số nguyên VND" trong tài liệu kỹ thuật]`
- Tiền chính chọn lúc tạo Hộ (FR-3). `[ASSUMPTION: không đổi được Tiền chính khi Hộ đã có Giao dịch]`
- Mỗi Tiền tệ phụ có một tỷ giá hiện hành trong cài đặt Hộ. Khi ghi Giao dịch bằng Tiền tệ phụ, tỷ giá hiện hành được điền sẵn và người ghi sửa được tỷ giá cho riêng Giao dịch đó; Giao dịch giữ tỷ giá đã lưu, báo cáo quy đổi theo tỷ giá này. (Theo Money Manager — thay quy tắc cũ "quy đổi theo tỷ giá của ngày Giao dịch".)
- Chủ hộ cập nhật được tất cả tỷ giá hiện hành cùng lúc, nhập tay hoặc áp dụng giá thị trường lấy tự động (FR-68; nguồn và cách áp dụng ở spine AD-31); cập nhật áp cho Giao dịch mới, không đổi Giao dịch cũ.
- Thu, Chi được ghi bằng tiền tệ của Tài khoản tiền của nó. `[ASSUMPTION: không ghi Thu/Chi bằng tiền tệ khác tiền tệ của Tài khoản tiền — kiểm tra trên máy đang dùng MM]`
- **Chuyển khoản nội bộ khác tiền tệ** (theo Money Manager): khi Tài khoản tiền nguồn và đích khác tiền tệ, Chuyển khoản lưu số tiền nguồn theo tiền tệ nguồn, tỷ giá, và số tiền đích đã quy đổi theo tiền tệ đích. Tỷ giá điền sẵn từ tỷ giá hiện hành; người ghi sửa được tỷ giá hoặc số tiền đích, cái còn lại tự tính lại. Số dư mỗi bên đổi theo tiền tệ của nó. Phí (FR-14) tính theo tiền tệ của Tài khoản tiền nguồn.
- **Tổng bằng Tiền chính** (theo Money Manager): báo cáo, Ngân sách, tổng Thu, Chi, Còn lại, tổng tài sản và tài sản ròng (FR-10, FR-24, FR-25, FR-26) quy đổi từng Giao dịch theo tỷ giá đã lưu của chính Giao dịch đó. Số dư ban đầu của Tài khoản tiền bằng Tiền tệ phụ quy đổi theo tỷ giá hiện hành lúc tạo Tài khoản tiền. `[ASSUMPTION: tỷ giá cho số dư ban đầu]`
- **Vàng** (FR-66, FR-67): mỗi Loại vàng là một tiền tệ của Hộ, đơn vị chỉ, lượng hoặc gram; mọi quy tắc ở FR-11 (tỷ giá đã lưu trên Giao dịch, Chuyển khoản khác tiền tệ, tổng Thu/Chi bằng Tiền chính) áp cho vàng, trừ cách định giá Số dư của Tài khoản vàng và Tài khoản riêng bằng vàng (FR-67).
- **Chữ số thập phân:** mỗi tiền tệ có số chữ số thập phân theo chuẩn của tiền tệ đó (VND: không có; USD, EUR: 2; vàng theo đơn vị: chỉ 2, lượng 3, gram 2). Ô nhập, máy tính trong ô số tiền (FR-16) và mọi chỗ hiển thị số tiền dùng đúng số chữ số này; cách gõ dấu thập phân ở FR-45. `[ASSUMPTION: theo chuẩn tiền tệ, Người dùng không tự chọn số chữ số như ở Money Manager]`

### 4.4 Quỹ và Danh mục

**Mô tả:** Quỹ trả lời câu hỏi "tiền này để làm gì"; Danh mục trả lời "tiền đã tiêu vào việc gì". Quỹ là một loại Tài khoản tiền giữ tiền cho một mục đích, như quỹ nhóm MoMo của cả nhà. Từ P3, Gói Miễn phí **giới hạn số Quỹ chung**; Tài khoản riêng không giới hạn. Realizes UJ-2, UJ-3.

#### FR-12: Danh mục
Chủ hộ có thể tạo, sửa, ẩn, xoá, sắp xếp Danh mục Thu/Chi hai cấp (cha/con). Hộ mới có bộ Danh mục mặc định theo ngôn ngữ của người tạo Hộ (FR-44).
- Danh mục đã ẩn không hiện khi ghi Giao dịch mới; Giao dịch cũ vẫn giữ Danh mục đó, vẫn hiện tên và vẫn được tính trong báo cáo. `[ASSUMPTION]`
- **Xoá Danh mục** (quyết định của chủ sản phẩm, 07/12/2026): Chủ hộ xoá được Danh mục, sau khi xác nhận.
  - Danh mục chưa có Giao dịch nào (trong những Giao dịch Chủ hộ thấy) bị xoá ngay.
  - Danh mục đã có Giao dịch: Chủ hộ phải chọn một Danh mục khác **cùng loại** (Thu hoặc Chi) đang dùng để nhận các Giao dịch đó, rồi Danh mục mới bị xoá. Từ lúc xoá, mọi Giao dịch của Danh mục cũ được tính và hiện dưới Danh mục nhận ở sổ, báo cáo, Ngân sách, tìm kiếm và lọc, file xuất, nên báo cáo vẫn đúng.
  - Việc chuyển áp cho mọi thứ trỏ tới Danh mục cũ, kể cả những thứ Chủ hộ không thấy: Thu/Chi trong Tài khoản riêng của Thành viên khác (FR-13), Mẫu giao dịch (FR-16), Giao dịch định kỳ (FR-17), phí chuyển khoản (FR-14), Giao dịch trong Thùng rác, và Giao dịch một máy khác ghi vào Danh mục cũ lúc offline rồi mới đồng bộ. Chủ hộ không đọc được Tài khoản riêng của người khác, nên các Giao dịch đó được chuyển mà không lộ gì cho Chủ hộ (số đếm trên màn xác nhận không gồm chúng). `[ASSUMPTION]`
  - Xoá Danh mục cha thì xoá luôn các Danh mục con của nó; Giao dịch của cả cha lẫn con chuyển sang Danh mục nhận. Muốn giữ Danh mục con nào thì chuyển nó sang Danh mục cha khác trước. Danh mục nhận không được là chính Danh mục đó hay một Danh mục con của nó. `[ASSUMPTION]`
  - Danh mục mặc định xoá được như mọi Danh mục. Danh mục "Phí" bị xoá thì phí chuyển khoản mới không có Danh mục điền sẵn, người ghi chọn (FR-14). Danh mục hệ thống của Giao dịch điều chỉnh số dư (FR-8) không hiện ở màn Danh mục nên không xoá được. `[ASSUMPTION]`
  - Ngân sách đặt cho Danh mục đã xoá không còn hiện và không cộng vào tổng Ngân sách; Ngân sách của Danh mục nhận giữ nguyên hạn mức, thực chi của nó gồm cả Giao dịch được chuyển sang (FR-26). `[ASSUMPTION]`
  - Xoá được khi offline. Ngay sau khi xoá có "Hoàn tác" (trả Danh mục và mọi Giao dịch về như cũ); ngoài lúc đó, Danh mục đã xoá không có trong Thùng rác và không khôi phục được. `[ASSUMPTION]`
  - Giao dịch được chuyển không có mục mới trong Lịch sử sửa (FR-15): chính Giao dịch không bị sửa; các phiên bản cũ trong Lịch sử sửa hiện tên Danh mục cũ kèm "(đã xoá)". `[ASSUMPTION]`
  - Money Manager 4.13.3: cách xoá Danh mục có Giao dịch chưa được ghi trong tài liệu `[ASSUMPTION: kiểm tra trên máy đang dùng MM]`; quyết định của chủ sản phẩm ở trên thắng dù Money Manager làm khác.
- Chủ hộ bật/tắt được Danh mục con (mặc định bật). Khi tắt, lúc ghi Giao dịch chỉ chọn Danh mục cấp cha; Giao dịch cũ đã gắn Danh mục con vẫn giữ nguyên và báo cáo vẫn đúng. (Theo Money Manager.)
- **Khác Money Manager có chủ đích:** ở Money Manager đây là cài đặt của app trên từng máy; ở OurMoney đây là cài đặt của Hộ. Lý do: nhiều người cùng ghi một sổ; nếu mỗi người một cài đặt thì người này ghi Danh mục con, người kia chỉ ghi Danh mục cha, và báo cáo theo Danh mục con của Hộ mất ý nghĩa.
- Mỗi Danh mục có thể có một icon, chọn từ bộ icon tuyển sẵn của app (Phosphor duotone); Danh mục chưa có icon hiện chữ cái đầu của tên. Bộ Danh mục mặc định (FR-44) có sẵn icon. Chỉ Chủ hộ đổi icon (cùng quyền với sửa Danh mục). Danh mục nhập từ Money Manager (FR-30) hoặc từ Excel (FR-57) không mang icon. `[ASSUMPTION]`
- **Khác Money Manager có chủ đích:** Money Manager dùng emoji làm icon Danh mục; OurMoney dùng một bộ icon vẽ đồng bộ (Phosphor duotone) để icon trông như nhau trên Android và web, không phụ thuộc phông emoji của máy (quyết định của chủ sản phẩm, 05/12/2026).

#### FR-13: Tài khoản chung, Tài khoản riêng và Quỹ (F04)
Quỹ là Tài khoản tiền loại Quỹ (§3): tiền để dành cho một mục đích, như quỹ nhóm MoMo của cả nhà. Chủ hộ có thể tạo, sửa, lưu trữ Quỹ chung; Chủ hộ và Người ghi có thể tạo, sửa, lưu trữ Tài khoản riêng của mình (FR-5). Tab Tài khoản có hai phần: **Tài khoản chung** (mọi Tài khoản tiền cả Hộ thấy, kể cả Quỹ chung) và **Tài khoản riêng** (chỉ của chính người xem) (Vuong, 31/12/2026). Mô hình này thay mô hình "Quỹ là nhãn phân bổ gắn trên Giao dịch" của tài liệu kỹ thuật, theo quyết định của chủ sản phẩm (25/11/2026).
- **Tiền vào, ra Quỹ:** nạp tiền = Chuyển khoản nội bộ từ Tài khoản tiền khác vào Quỹ; chi từ Quỹ = Chi có Tài khoản tiền là Quỹ đó; rút ra hay chuyển sang Quỹ khác = Chuyển khoản nội bộ ra khỏi Quỹ. Thu ghi thẳng vào Quỹ cũng được (ví dụ tiền mừng).
- **Số dư Quỹ** tính như mọi Tài khoản tiền: số dư ban đầu + Thu − Chi ± Chuyển khoản nội bộ (FR-7). Quỹ có mọi tính năng của Tài khoản tiền: tiền tệ (FR-11; Tài khoản riêng có thể bằng một Loại vàng của Hộ hoặc một Loại vàng riêng của chủ Quỹ — Tài khoản riêng bằng vàng, FR-66), nhóm, thứ tự, Tính vào tổng, ẩn, xoá và khôi phục, chi tiết theo ngày/tháng/năm (FR-7). `[ASSUMPTION: Quỹ mới mặc định thuộc nhóm "Quỹ"]`
- Giao dịch **không còn trường Quỹ**; Quỹ của một Giao dịch chính là Tài khoản tiền của nó. Báo cáo theo Quỹ là báo cáo theo các Tài khoản tiền loại Quỹ (FR-24); lọc theo Quỹ là lọc theo Tài khoản tiền (FR-25).
- **Lưu trữ Quỹ** là ẩn Tài khoản tiền đó (FR-7): không ghi được Giao dịch mới vào, ra hay trong Quỹ; Giao dịch cũ và báo cáo lịch sử giữ nguyên; Chủ hộ (với Quỹ chung) hoặc chủ Quỹ (với Tài khoản riêng) bỏ lưu trữ được. `[ASSUMPTION]`
- (Áp dụng từ P3) Ở Gói Miễn phí, tạo Quỹ chung vượt giới hạn bị chặn và app giới thiệu Gói trả phí. Giới hạn chỉ đếm Tài khoản tiền loại Quỹ chung; các loại Tài khoản tiền khác và Tài khoản riêng không giới hạn. Con số giới hạn chỉnh từ xa được, không cần phát hành app (FR-36, Q3). Quỹ chung đã lưu trữ không tính vào giới hạn. `[ASSUMPTION]`
- Khi Hộ về Gói Miễn phí (FR-34) và số Quỹ chung vượt giới hạn: không Quỹ nào bị xoá; các Quỹ chung vượt giới hạn (tạo sau cùng) chuyển sang chỉ đọc cho đến khi Hộ có Gói trả phí trở lại hoặc Chủ hộ lưu trữ bớt Quỹ chung. Quỹ chỉ đọc vẫn hiện Số dư và vẫn tính vào tổng; không ghi được Thu, Chi hay Chuyển khoản vào Quỹ, nhưng vẫn rút được tiền ra (Chuyển khoản ra) để tiền không bị kẹt; Giao dịch cũ vẫn sửa được. `[ASSUMPTION]`
- **Loại và nhóm của Tài khoản riêng** (Vuong, 31/12/2026): Chủ hộ và Người ghi tạo được Tài khoản riêng thuộc mọi loại thường; chỉ thẻ ghi nợ, thẻ tín dụng và Tài khoản vàng là luôn chung (vàng riêng dùng loại Quỹ, FR-66). Mỗi người có nhóm riêng cho Tài khoản riêng của mình, tạo, đổi tên, xoá và sắp xếp y như nhóm của Tài khoản chung, không ai khác thấy (Vuong, 02/01/2027); tài khoản chưa xếp nhóm thì hiện theo loại. Đổi được loại sau khi tạo, không đổi được chung thành riêng ở form (dùng "Chuyển thành Tài khoản riêng", FR-7).
- **Riêng tư của Tài khoản riêng** — thực thi ở máy chủ, không chỉ ẩn trên giao diện.
  - Chỉ chủ Quỹ thấy tên, Số dư và mọi Thu, Chi ghi trong Tài khoản riêng của mình, và Loại vàng riêng của mình (FR-66). Chủ hộ không có ngoại lệ: Chủ hộ chịu trách nhiệm cả sổ nhưng không đọc được Tài khoản riêng của người khác, kể cả của vợ/chồng.
  - Thành viên khác, kể cả Chủ hộ, chỉ thấy các Chuyển khoản nội bộ vào hoặc ra khỏi Tài khoản riêng: phía Quỹ hiện "Tài khoản riêng", không có tên. Các Chuyển khoản này vẫn tính vào Số dư của Tài khoản tiền phía bên kia.
  - Thu, Chi ghi trong Tài khoản riêng **bị ẩn hoàn toàn** với người khác: không có trong sổ, báo cáo, Ngân sách, tìm kiếm và lọc, file xuất, Lịch sử sửa, widget, nhắc và thông báo, dữ liệu gửi Trợ lý AI của họ. Số dư Tài khoản riêng của người khác không cộng vào tổng tài sản, tài sản ròng họ xem (FR-10). `[ASSUMPTION: Số dư Tài khoản riêng không vào tổng của người khác]`
  - **Báo cáo khác nhau theo người xem:** với cùng một Hộ và cùng một Kỳ, tổng Thu, Chi, Còn lại, thực chi so với Ngân sách và tài sản ròng mà chủ Tài khoản riêng thấy có thể khác con số Thành viên khác thấy. Đây là hệ quả có chủ đích của riêng tư Tài khoản riêng; app ghi rõ trên báo cáo rằng con số không gồm Tài khoản riêng của người khác. `[ASSUMPTION: cách ghi chú trên báo cáo do UX chốt]`
  - Chủ Quỹ ghi, sửa, xoá mọi Giao dịch có Tài khoản riêng của mình. Thành viên được ghi khác có thể ghi một Chuyển khoản **vào** Tài khoản riêng của người khác (chọn đích hiện là "Tài khoản riêng" của người đó, không thấy tên và Số dư), sửa hoặc xoá Chuyển khoản do chính mình tạo; không ghi được Chuyển khoản ra hay Thu/Chi bên trong Tài khoản riêng của người khác. (Quyết định của chủ sản phẩm, 25/11/2026; giải Q15.)
  - Mỗi Thành viên có Tài khoản riêng chọn một Tài khoản riêng bằng Tiền chính loại tiền mặt, ngân hàng, ví điện tử, tiết kiệm hoặc Quỹ làm **Tài khoản nhận tiền mặc định**. Người khác chỉ thấy một đích "Tài khoản riêng của <tên>"; tiền chuyển vào đó vào Tài khoản nhận tiền mặc định, chủ Quỹ tự chuyển tiếp giữa các Tài khoản riêng của mình. (Quyết định của chủ sản phẩm, 25/11/2026, từ review UX.)
  - Giao dịch định kỳ (FR-17) có Tài khoản riêng chỉ do thiết bị của chủ Quỹ sinh; Mẫu giao dịch (FR-16) dùng Tài khoản riêng chỉ chủ Quỹ thấy. `[ASSUMPTION]`
  - Quy tắc áp cho mọi nơi dữ liệu đi ra: sổ và mọi cách xem (FR-25), chi tiết Tài khoản tiền (FR-7), tài sản ròng (FR-10), danh sách lần lặp sắp tới (FR-17), Lịch sử sửa (FR-15), Mẫu giao dịch và gợi ý ghi chú (FR-16), báo cáo kể cả xu hướng (FR-24, FR-27), Ngân sách (FR-26), Carry-over (FR-54), tìm kiếm và lọc (FR-25), sao chép và sửa hàng loạt (FR-51, FR-52), widget (FR-22), file xuất Excel/CSV/JSON/PDF (FR-27, FR-31), nhập Excel (FR-57), dữ liệu gửi Trợ lý AI (FR-41, CR-9), thông báo đẩy và nhắc (FR-28, FR-29, FR-56).
- Tài khoản riêng của Thành viên rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản bị xoá hẳn (FR-6, FR-31).

### 4.5 Giao dịch

**Mô tả:** Trái tim của sản phẩm: ghi nhanh, ghi offline, ghi đúng. Realizes UJ-2, UJ-3, UJ-5.

#### FR-14: Ghi Giao dịch (F05)
Chủ hộ và Người ghi có thể tạo, sửa, xoá Giao dịch Thu, Chi, Chuyển khoản nội bộ.
- **Thu, Chi:** số tiền, ngày giờ, Tài khoản tiền (có thể là một Quỹ, FR-13), Danh mục, ghi chú, Tag, ảnh (FR-19).
- **Số tiền âm:** Thu hoặc Chi được phép có số tiền âm để ghi hoàn tiền, cashback, hoặc người khác trả lại phần của họ, vào cùng Danh mục với khoản gốc. Báo cáo, Ngân sách và mọi tổng cộng trừ thẳng (ví dụ Chi −25.000đ làm giảm tổng Chi của Danh mục đó). (Theo Money Manager.)
- **Chuyển khoản nội bộ** là **một** bản ghi gồm: Tài khoản tiền nguồn, Tài khoản tiền đích, số tiền, phí (tuỳ chọn), ghi chú, Tag, ngày giờ. Chuyển khoản nội bộ **không có Danh mục**. Nạp vào, rút ra khỏi Quỹ và chuyển giữa các Quỹ đều là Chuyển khoản nội bộ (FR-13). Khi ghi, đổi chiều nguồn ⇄ đích được bằng một chạm. (Theo Money Manager.)
- Chuyển khoản giữa hai Tài khoản tiền khác tiền tệ: thêm tỷ giá và số tiền đích (FR-11).
- Quy tắc "Chuyển khoản không có Danh mục" áp ở mọi nơi tạo Giao dịch: Mẫu giao dịch Chuyển khoản không có Danh mục (FR-16); Chuyển khoản không tách được (FR-18); Giao dịch đề xuất là Chuyển khoản không có Danh mục (FR-37, FR-41); dòng Chuyển khoản trong file nhập bỏ qua cột Danh mục (FR-30, FR-57).
- Chuyển khoản nội bộ không xuất hiện trong tổng Thu hay Chi, trừ ngoại lệ Chuyển khoản tính như Chi (FR-50).
- **Phí chuyển khoản** được ghi thành một khoản Chi từ Tài khoản tiền nguồn, bằng tiền tệ của Tài khoản tiền nguồn, gắn với Chuyển khoản đó: Tài khoản tiền nguồn giảm số tiền cộng phí, Tài khoản tiền đích tăng đúng số tiền. Phí là Chi của Tài khoản tiền nguồn, kể cả khi nguồn là một Quỹ. Sửa hoặc xoá Chuyển khoản thì phí đi theo. (Theo Money Manager.) `[ASSUMPTION: khoản phí vào Danh mục Chi "Phí" có sẵn trong bộ mặc định, đổi được]`
- Mỗi Giao dịch lưu Người tạo và người sửa cuối.
- Xoá Giao dịch là xoá mềm, khôi phục được trong 30 ngày. `[ASSUMPTION: thời hạn]`

#### FR-51: Sao chép Giao dịch
Chủ hộ và Người ghi có thể sao chép một Giao dịch thành Giao dịch mới, chọn **giữ ngày gốc** hoặc **lấy ngày hôm nay**. (Theo Money Manager.)
- Bản sao mở ở form ghi để sửa trước khi lưu, rồi là một Giao dịch độc lập với Người tạo là người sao chép. `[ASSUMPTION]`
- Bản sao không chép ảnh (FR-19), Lịch sử sửa, hay liên kết Giao dịch định kỳ và Trả góp. `[ASSUMPTION]`
- Nếu Giao dịch gốc là Chuyển khoản vào hoặc ra Tài khoản riêng của người khác, bản sao để trống phía Tài khoản riêng đó để người sao chép chọn lại Tài khoản tiền (FR-13). `[ASSUMPTION]`

#### FR-52: Sửa hàng loạt
Chủ hộ và Người ghi có thể chọn nhiều Giao dịch, hoặc chọn tất cả kết quả tìm kiếm/lọc (FR-25), rồi cùng lúc đổi ngày, ghi chú và các trường khác, hoặc xoá. (Theo Money Manager.)
- Trường đổi được cùng lúc: ngày, ghi chú, Tài khoản tiền, Danh mục, Tag. `[ASSUMPTION: danh sách trường ngoài ngày và ghi chú]`
  - Danh mục chỉ áp cho Giao dịch cùng loại với Danh mục (Danh mục Chi cho Chi, Danh mục Thu cho Thu).
  - Tài khoản tiền chỉ áp cho Thu, Chi; Chuyển khoản nội bộ trong lựa chọn được bỏ qua với trường này.
  - Giao dịch bị bỏ qua được nêu rõ số lượng trên màn xác nhận. `[ASSUMPTION]`
- Trước khi áp, app hiện số Giao dịch sẽ đổi và xin xác nhận. Mỗi Giao dịch bị đổi có một mục trong Lịch sử sửa (FR-15); xoá hàng loạt là xoá mềm (FR-14).
- Tài khoản tiền mới chỉ chọn được trong các Tài khoản tiền người sửa được xem (kể cả Tài khoản riêng của chính họ). Chuyển khoản vào/ra Tài khoản riêng của người khác không chọn được để sửa hàng loạt (FR-13).

#### FR-15: Lịch sử sửa
Mọi Thành viên có thể xem Lịch sử sửa của một Giao dịch mình được xem: ai sửa, lúc nào, giá trị trước và sau. Theo FR-13, người khác không thấy Lịch sử sửa của Thu/Chi trong Tài khoản riêng, và phía Tài khoản riêng của Chuyển khoản hiện là "Tài khoản riêng" ở mọi phiên bản. `[ASSUMPTION: Lịch sử sửa là tính năng mới, tài liệu kỹ thuật chưa có]`
- Khi hai Thành viên sửa cùng Giao dịch lúc mất mạng, bản có thời điểm sửa trên thiết bị muộn hơn được giữ, bản còn lại nằm trong Lịch sử sửa; không bản sửa nào mất hẳn. Realizes UJ-2.
- Xung đột được giải quyết theo cả Giao dịch, không ghép từng trường. Xoá thắng sửa, bất kể thời điểm sửa; Giao dịch bị xoá vẫn khôi phục được (FR-14). Thiết bị có đồng hồ chạy nhanh hơn giờ máy chủ quá 5 phút không lưu được bản sửa lên máy chủ và báo "Kiểm tra giờ trên máy"; bản sửa vẫn nằm trên máy cho tới khi chỉnh lại giờ. (Kiến trúc AD-12, 26/11/2026.) `[ASSUMPTION: ngưỡng 5 phút]`

#### FR-16: Nhập nhanh (F17)
Chủ hộ và Người ghi có thể tạo Mẫu giao dịch và ghi từ Mẫu bằng một chạm; ô số tiền tự tính phép tính (`+ − × ÷`), giữ phần thập phân theo tiền tệ của Tài khoản tiền (FR-11).
- Mẫu Thu, Chi điền sẵn Danh mục, Tài khoản tiền (kể cả Quỹ), và tuỳ chọn số tiền, ghi chú, Tag; không có trường Quỹ (FR-13). Mẫu Chuyển khoản điền Tài khoản tiền nguồn và đích, không có Danh mục (FR-14). `[ASSUMPTION: các trường của Mẫu]`
- Từ lúc mở app (đã mở khoá) đến lúc lưu một Giao dịch từ Mẫu không quá 4 thao tác: [+], chọn Mẫu, gõ số tiền, Lưu; 3 thao tác khi Mẫu có sẵn số tiền. *(Chủ sản phẩm, 31/12/2026: bỏ Trang chủ, hàng Mẫu ở đầu form ghi; trước đó là 3 thao tác.)*
- Mục tiêu trên áp dụng cho cả app Android lẫn bản web trên trình duyệt điện thoại (FR-21), ngay từ P1.
- **Tự hoàn thành ghi chú:** khi gõ ghi chú, app gợi ý các ghi chú đã dùng; chọn một gợi ý thì điền ghi chú đó. Người dùng xoá (đặt lại) được lịch sử gợi ý trong cài đặt. (Theo Money Manager.) `[ASSUMPTION: gợi ý lấy từ ghi chú của các Giao dịch người dùng được xem trong Hộ; đặt lại chỉ áp cho người đó]`

#### FR-17: Giao dịch định kỳ (F16)
Chủ hộ và Người ghi có thể tạo Giao dịch định kỳ Thu, Chi, Chuyển khoản nội bộ lặp **mỗi N ngày, tuần, tháng hoặc năm** (ví dụ mỗi 2 tuần, mỗi 3 tháng); sửa hoặc bỏ qua một lần mà không đổi cả chuỗi. (Theo Money Manager.)
- Mỗi Giao dịch định kỳ chọn cách lần lặp kế tiếp hiện trong sổ: **vào đúng ngày** của nó, hoặc **từ ngày đầu Kỳ** chứa ngày đó (FR-23; hiện trước như Giao dịch có ngày trong tương lai). `[ASSUMPTION: "đầu tháng" của Money Manager là đầu Kỳ của Hộ; lần lặp hiện trước tính vào Số dư và báo cáo theo ngày của nó — kiểm tra trên máy đang dùng MM]`
- Lần lặp hằng tháng hoặc hằng năm vào ngày 29–31 rơi vào tháng không có ngày đó thì dùng ngày cuối tháng. Quy tắc này cũng áp cho ngày chốt sao kê và ngày thanh toán thẻ (FR-9). `[ASSUMPTION]`
- Thành viên xem được danh sách các lần lặp sắp tới của mọi Giao dịch định kỳ mình được xem, sắp theo ngày; Giao dịch định kỳ có Tài khoản riêng của người khác xử lý theo FR-13.
- Một lần lặp chỉ sinh đúng một Giao dịch dù nhiều thiết bị trong Hộ cùng mở app.
- Lần lặp đến hạn khi tất cả thiết bị đều mất mạng sẽ được sinh khi thiết bị đầu tiên có mạng trở lại, với ngày giờ đúng của lần lặp.
- Chỉ thiết bị của Thành viên được ghi sinh lần lặp, khi app được mở lúc có mạng; thiết bị của Người xem không sinh. `[ASSUMPTION]`

#### FR-53: Trả góp
Khi ghi một khoản Chi trên thẻ tín dụng (FR-9), Chủ hộ và Người ghi có thể chọn trả góp n tháng. (Theo Money Manager.) Mua trả góp ngoài thẻ (ví dụ công ty tài chính) ghi bằng Tài khoản tiền loại khoản vay (FR-10).
- **Cả số tiền là một khoản Chi vào ngày mua** (quyết định của chủ sản phẩm, 25/11/2026, như Money Manager gia đình đang dùng): báo cáo, Ngân sách và dư nợ thẻ tính đủ số tiền từ ngày mua. App không ghi thêm Giao dịch nào cho từng phần, nên không có Chi bị đếm hai lần.
- Theo dõi Trả góp chỉ hiện: đã trả x/n, số tiền còn lại, tổng số tiền. Mỗi phần = tổng chia n; phần lẻ do chia không hết dồn vào phần đầu. Một phần được tính là đã trả khi nó đến hạn trong một chu kỳ sao kê đã chốt. `[ASSUMPTION: x/n tính theo chu kỳ sao kê đã chốt]`
- Phần đến hạn mỗi chu kỳ chỉ dùng để tính số phải trả của thẻ (FR-9), thay cho cả khoản (ví dụ ở FR-9).
- Sửa hoặc dừng Trả góp (ví dụ tất toán sớm): khoản Chi gốc giữ nguyên; các phần chưa đến hạn được tính lại hoặc dồn hết vào chu kỳ sao kê kế tiếp. `[ASSUMPTION]`

#### FR-18: Tách Giao dịch (F21) — P2
Chủ hộ và Người ghi có thể tách một Giao dịch Thu hoặc Chi thành nhiều Dòng tách, mỗi dòng một Danh mục. Mọi Dòng tách dùng chung Tài khoản tiền (kể cả Quỹ) của Giao dịch; Chuyển khoản nội bộ không tách được (FR-14).
- Tổng Dòng tách phải bằng số tiền Giao dịch; app không cho lưu nếu lệch.
- Báo cáo theo Danh mục và Ngân sách tính theo từng Dòng tách.

#### FR-19: Ảnh hoá đơn (F25)
Chủ hộ và Người ghi có thể đính kèm **nhiều ảnh** vào một Giao dịch, chụp mới hoặc chọn từ máy; mọi Thành viên xem được ảnh và lưu ảnh về máy. (Theo Money Manager.)
- Ảnh được nén trước khi tải lên.
- Ảnh đính kèm lúc mất mạng được tải lên khi có mạng lại (FR-20). `[ASSUMPTION]`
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
- **Từ P1**, trên trình duyệt điện thoại (kể cả Safari trên iPhone), bố cục một cột vừa màn hình và ghi nhanh từ Mẫu đạt cùng mục tiêu số thao tác như app Android (FR-16). Đây là cách người dùng iPhone ghi sổ ở P1–P2, với mọi tính năng ngang bằng Money Manager của §9.1 trừ widget; nhắc ghi sổ chỉ ở mức cố gắng (FR-56). Realizes UJ-1, UJ-2.
- Bản web ghi được khi mất mạng (FR-20) sau khi đã mở ít nhất một lần lúc có mạng. `[ASSUMPTION]`
- Trên bản web, khoá app (FR-2) dùng PIN; sinh trắc học chỉ có khi trình duyệt hỗ trợ. Tính năng phụ thuộc nền tảng bị giới hạn trên bản web cho tới khi có app iOS: không có widget (FR-22); thông báo đẩy và nhắc ghi sổ (FR-56) chỉ ở mức cố gắng; giới hạn cụ thể ở [addendum.md](addendum.md) §10. `[ASSUMPTION]`
- Bản web chỉ có banner mỏng ở Gói Miễn phí (FR-35, sửa 29/12/2026).

#### FR-22: Widget (F26) — P1 (Android), P3 (iOS)
Người dùng có thể đặt widget trên màn hình chính Android để ghi nhanh và xem tổng thu chi Kỳ hiện tại. (Theo Money Manager.)
- **Widget ghi nhanh:** nút Thu, Chi, Chuyển khoản nội bộ mở thẳng form ghi; tuỳ chọn hiện các Mẫu giao dịch (FR-16) để ghi bằng một chạm. `[ASSUMPTION: các kiểu widget cụ thể do UX chốt theo 3 kiểu widget của Money Manager]`
- **Widget tổng:** Thu, Chi, Còn lại của Kỳ hiện tại, cùng quy tắc tổng của FR-25 (gồm ngoại lệ FR-50) và theo quyền xem của người dùng (FR-13).
- Người dùng chỉnh được độ trong suốt của widget.
- Widget theo quyền Vai trò: Người xem và Người ghi tạm khoá không thấy nút ghi. `[ASSUMPTION]`
- Khi khoá app (FR-2) đang bật, widget không hiện số tiền, và nút ghi mở form chỉ sau khi mở khoá. `[ASSUMPTION]`
- Widget tuân theo quy tắc riêng tư của Tài khoản riêng (FR-13): không hiện Tài khoản riêng hay Thu/Chi trong Tài khoản riêng của người khác. Không có widget trên bản web ([addendum.md](addendum.md) §10).
- **Lối tắt ghi nhanh** (quyết định của chủ sản phẩm, 07/12/2026): ngoài widget, Chủ hộ và Người ghi mở form ghi Giao dịch nhanh từ các bề mặt sau. Mọi bề mặt **chỉ mở form** (có thể chọn sẵn loại Thu/Chi/Chuyển khoản), không bao giờ tự ghi; theo cùng quy tắc Vai trò, khoá app và riêng tư như widget ở trên; không chứa số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ hay Hộ.
  - **Thông báo ghi nhanh** (app Android): một thông báo nằm trên thanh thông báo với nút Chi, Thu, Chuyển khoản. Người dùng bật/tắt trong Cài đặt, theo thiết bị; mặc định tắt. Thông báo hiện lại sau khi khởi động lại máy hoặc cập nhật app; nếu người dùng vuốt bỏ (Android 14 trở lên cho vuốt bỏ), thông báo hiện lại lần mở app kế tiếp. Cần quyền thông báo (Android 13 trở lên), xin theo cùng cách với nhắc ghi sổ (FR-56). `[ASSUMPTION: mặc định tắt; theo thiết bị; vuốt bỏ thì hiện lại khi mở app]`
  - **Ô Cài đặt nhanh** (app Android): ô "Ghi Chi" trong bảng Cài đặt nhanh, mở form ghi Chi (mở khoá máy trước nếu máy đang khoá). `[ASSUMPTION: một ô Ghi Chi, không có bộ chọn loại]`
  - **Lối tắt trên biểu tượng app:** nhấn giữ biểu tượng app Android hiện "Ghi Chi", "Ghi Thu", "Chuyển khoản", ghim được ra màn hình chính; bản web đã cài như app trên Android Chrome hiện "Ghi Chi", "Ghi Thu". Safari iPhone không hỗ trợ lối tắt của bản web. `[ASSUMPTION: tên lối tắt của bản web bằng tiếng Việt]`
  - Người xem và Người ghi tạm khoá: không có thông báo ghi nhanh và lối tắt Android; ô Cài đặt nhanh hiện "Chỉ xem"; lối tắt đã ghim hoặc lối tắt của bản web đưa về Sổ kèm lời báo không ghi được. `[ASSUMPTION]`
  - Money Manager 4.13.3 có ghi nhanh từ thanh thông báo hay không: chưa rõ `[ASSUMPTION: kiểm tra trên máy đang dùng MM]`. Ô Cài đặt nhanh và lối tắt là phần riêng của OurMoney theo yêu cầu của chủ sản phẩm.

### 4.7 Báo cáo, Ngân sách, tìm kiếm

**Mô tả:** Biết tiền đi đâu, theo Kỳ của Hộ. Realizes UJ-3.

#### FR-23: Kỳ tuỳ chỉnh (F20)
Chủ hộ có thể chọn ngày bắt đầu Kỳ (1–28) và ngày đầu tuần; mọi báo cáo và Ngân sách tính theo Kỳ này, mọi báo cáo và cách xem theo tuần (FR-24, FR-25) tính theo ngày đầu tuần này.
- Có cài đặt ngày đầu tuần như Money Manager (thay quy tắc cũ "ngày đầu tuần theo Ngôn ngữ giao diện" ở FR-45). `[ASSUMPTION: mặc định Thứ Hai]`
- **Khác Money Manager có chủ đích:** ở Money Manager ngày đầu tuần là cài đặt của app trên từng máy; ở OurMoney đây là cài đặt của Hộ. Lý do: nếu mỗi người một ngày đầu tuần, tổng theo tuần của cùng một sổ sẽ khác nhau giữa vợ và chồng, đúng điều OurMoney muốn tránh. Ngày bắt đầu Kỳ cũng là cài đặt của Hộ vì cùng lý do.
- Đổi ngày bắt đầu Kỳ có hiệu lực ngay cho cả báo cáo lẫn Ngân sách: mọi Kỳ, kể cả Kỳ hiện tại, được tính lại theo ranh giới mới; Ngân sách theo Danh mục giữ hạn mức đã đặt của mỗi Kỳ, chỉ đổi ranh giới, để biểu đồ Ngân sách so với thực chi luôn dùng cùng một khoảng. `[ASSUMPTION: như Money Manager, nơi ngày bắt đầu tháng là cài đặt hiển thị — kiểm tra trên máy đang dùng MM]`

#### FR-24: Báo cáo cơ bản (F07)
Thành viên có thể xem Thu, Chi, chênh lệch theo Kỳ, theo Danh mục, theo Tài khoản tiền, theo Quỹ (các Tài khoản tiền loại Quỹ, FR-13), theo Người tạo.
- **Dạng biểu đồ:** phân bổ theo Danh mục, Tài khoản tiền, Người tạo là biểu đồ tròn (vòng) kèm danh sách, theo Money Manager (Vuong, 31/12/2026).
- **Loại khoảng thời gian:** tuần (theo ngày đầu tuần, FR-23), tháng (theo Kỳ), năm, hoặc khoảng tuỳ chọn. (Theo Money Manager.)
- **Xu hướng nhiều khoảng** (Miễn phí, theo Money Manager; chuyển từ FR-27): biểu đồ Thu, Chi qua nhiều khoảng liên tiếp. Chạm một Danh mục trong báo cáo để xem biểu đồ xu hướng của riêng Danh mục đó qua nhiều khoảng. Bảng so sánh mọi Danh mục qua nhiều Kỳ đặt cạnh nhau thuộc Báo cáo nâng cao (FR-27).
- Chuyển khoản nội bộ không xuất hiện trong tổng Thu hay Chi, trừ ngoại lệ Chuyển khoản tính như Chi (FR-50). Phí chuyển khoản tính là Chi (FR-14). Số tiền âm được trừ thẳng vào Danh mục của nó (FR-14).
- Giao dịch của Tài khoản tiền đã tắt "Tính vào tổng" vẫn được tính (FR-7).
- Mọi tổng bằng Tiền chính, quy đổi theo tỷ giá đã lưu của từng Giao dịch (FR-11).
- **Báo cáo theo Tài khoản tiền và theo Quỹ:** mỗi khoản Chi thuộc đúng một Tài khoản tiền, kể cả phí chuyển khoản và Chuyển khoản tính như Chi (thuộc Tài khoản tiền nguồn, FR-14, FR-50), nên tổng các dòng bằng tổng Chi của báo cáo. Báo cáo theo Quỹ chỉ gồm các Tài khoản tiền loại Quỹ: Thu, Chi của từng Quỹ, và tiền nạp vào, rút ra (Chuyển khoản, không tính là Thu/Chi). `[ASSUMPTION: báo cáo theo Quỹ hiện cả tiền nạp, rút]`
- Mỗi người xem chỉ thấy Tài khoản riêng của chính mình; Thu/Chi trong Tài khoản riêng của người khác không có trong báo cáo của họ, nên báo cáo khác nhau theo người xem (FR-13).

#### FR-25: Xem sổ, tìm kiếm và hiển thị (F19)
Thành viên có thể xem sổ theo nhiều cách, tìm theo ghi chú, lọc theo Tài khoản tiền (một hay nhiều Tài khoản tiền, hoặc theo loại — ví dụ mọi Quỹ), Danh mục, Người tạo, Tag, khoảng thời gian; chọn giao diện sáng/tối. (Cách xem sổ theo Money Manager.)
- **Các cách xem sổ:**
  - **Ngày** — Giao dịch nhóm theo ngày, có Thu, Chi và số dư cuối ngày của mỗi ngày. Số dư cuối ngày ở Sổ là tài sản ròng (FR-10) mà người xem thấy ở cuối ngày đó; ẩn khi đang tìm hoặc lọc. (Vuong, 31/12/2026.)
  - **Lịch** — lịch tháng có Thu, Chi, Còn lại từng ngày.
  - **Tuần** — tổng Thu, Chi, Còn lại của từng tuần trong Kỳ (tuần bắt đầu theo FR-23); tuần đầu và tuần cuối của Kỳ có thể ít hơn 7 ngày vì bị cắt ở ranh giới Kỳ. `[ASSUMPTION: kiểm tra trên máy đang dùng MM]`
  - **Tháng** — tổng Thu, Chi, Còn lại của từng Kỳ trong năm (mỗi "tháng" là một Kỳ, FR-23), để so các tháng với nhau.
  - **Tổng kết** — Thu, Chi, Còn lại của Kỳ, chi theo Tài khoản tiền và tình hình Ngân sách (FR-26).
- Sổ và chi tiết Tài khoản tiền (FR-7) có cùng một cách bày và cùng tìm, lọc, chọn nhiều; trên điện thoại khoảng đang xem và các tổng luôn ở trên khi cuộn, lướt trái/phải để sang khoảng sau/trước. (Vuong, 31/12/2026.)
- Mỗi cách xem hiện tổng Thu, Chi của khoảng đang xem và số dư cuối khoảng (tài sản ròng, thay Còn lại từ 31/12/2026; kết quả tìm/lọc vẫn hiện Còn lại của kết quả); Chuyển khoản nội bộ không tính vào các tổng này, trừ ngoại lệ FR-50. Tổng bằng Tiền chính theo FR-11 và theo quyền xem của người xem (FR-13).
- Ghi chú theo ngày (FR-55) hiện ở cách xem Ngày và Lịch; dòng chuyển số dư từ Kỳ trước (FR-54) hiện khi Hộ bật.
- Mỗi Người dùng chọn màn mở đầu của sổ: Ngày hoặc Lịch. `[ASSUMPTION: theo từng Người dùng]`
- Mỗi Người dùng đổi được màu hiển thị Thu và Chi (mặc định theo thiết kế). (Theo Money Manager.) `[ASSUMPTION: theo từng Người dùng]`
- Mỗi Người dùng chọn được chủ đề màu của app trong Cài đặt; mặc định là chủ đề navy deepBlue. Có 29 chủ đề và **trước mắt tất cả đều miễn phí** (Vuong, 31/12/2026). Khi bán lại chủ đề, 5 chủ đề (deepBlue, bigStone, money, indigoM3, sakura) vẫn miễn phí, các chủ đề còn lại cần Gói trả phí (§5) và hiện khoá. Chủ đề không đổi màu Thu/Chi và không đổi chế độ sáng/tối. (Quyết định của chủ sản phẩm, 05/12/2026; không có trong Money Manager.) `[ASSUMPTION: theo từng Người dùng]`
- Mỗi Người dùng chọn được kiểu màu icon Danh mục trong Cài đặt: theo Danh mục (mặc định; màu theo nhóm của icon, Danh mục không lưu màu), theo loại Giao dịch (Chi, Thu, Chuyển khoản), hoặc đơn sắc. Lựa chọn theo từng Người dùng, đồng bộ giữa các thiết bị của người đó, không đổi màn của Thành viên khác; có ở mọi Gói. (Quyết định của chủ sản phẩm, 10/12/2026; Money Manager dùng emoji cho từng Danh mục, đây là cách vẽ riêng của OurMoney.)
- Tìm kiếm theo ghi chú cũng tìm trong Ghi chú theo ngày (FR-55).
- Lọc nhiều điều kiện cùng lúc lấy những Giao dịch thoả tất cả điều kiện; danh sách kết quả hiện tổng Thu và tổng Chi của kết quả (cùng quy tắc Chuyển khoản như trên) và chọn được tất cả kết quả để sửa hàng loạt (FR-52). `[ASSUMPTION]`
- Tìm kiếm và lọc không trả về Thu/Chi trong Tài khoản riêng của người khác, và không lọc được theo Tài khoản riêng của người khác (FR-13).

#### FR-54: Chuyển số dư sang Kỳ sau (Carry-over)
Chủ hộ có thể bật cài đặt Hộ "Chuyển số dư sang Kỳ sau" (mặc định tắt). Khi bật, số Còn lại (Thu − Chi) cuối mỗi Kỳ được chuyển sang đầu Kỳ kế tiếp trên các cách xem sổ (FR-25). Từ 31/12/2026 Sổ hiện số dư cuối kỳ thay cho Còn lại, nên phần chuyển sang chỉ hiện ở dòng riêng. (Theo Money Manager.)
- Phần chuyển sang hiện thành một dòng riêng đầu Kỳ, không phải Giao dịch, và đã gồm phần chuyển từ các Kỳ trước nữa. Chuỗi bắt đầu từ Kỳ đầu tiên có Giao dịch trong Hộ, kể cả dữ liệu nhập từ Money Manager (FR-30), dù cài đặt được bật sau đó. `[ASSUMPTION: điểm bắt đầu — kiểm tra trên máy đang dùng MM]`
- Dòng chuyển sang hiện ở cách xem Ngày, Lịch và Tổng kết; cách xem Tuần và Tháng không có dòng này. `[ASSUMPTION: kiểm tra trên máy đang dùng MM]`
- Còn lại tính theo cùng quy tắc tổng của FR-25 (gồm ngoại lệ FR-50) và theo quyền xem của người xem (FR-13).
- Màn Tài khoản tiền luôn hiện Số dư lũy kế, dù bật hay tắt cài đặt này.
- Dòng chuyển sang không tính vào báo cáo Thu/Chi (FR-24) hay Ngân sách (FR-26). `[ASSUMPTION: kiểm tra trên máy đang dùng MM]`

#### FR-55: Ghi chú theo ngày
Chủ hộ và Người ghi có thể tạo, sửa, xoá Ghi chú theo ngày: nội dung chữ gắn với một ngày, không phải Giao dịch, không có số tiền, tuỳ chọn một màu. (Theo Money Manager — tab Note.)
- Một ngày có thể có nhiều Ghi chú theo ngày. Ghi chú theo ngày hiện ở cách xem Ngày và Lịch (FR-25), có danh sách riêng, và tìm được (FR-25).
- Mọi Thành viên của Hộ thấy mọi Ghi chú theo ngày. `[ASSUMPTION: cả Hộ thấy]`
- Ghi, sửa được khi mất mạng và đồng bộ như Giao dịch (FR-20); có trong file xuất của Hộ (FR-31). `[ASSUMPTION]`

#### FR-26: Ngân sách cơ bản (F24) — Miễn phí
Chủ hộ có thể đặt Ngân sách theo Danh mục cho mỗi Kỳ; mọi Thành viên xem được biểu đồ Ngân sách so với thực chi. Có từ P1, như Money Manager.
- Thực chi tính theo cùng quy tắc của báo cáo (FR-24): số tiền âm được trừ thẳng; quy đổi về Tiền chính theo tỷ giá đã lưu của từng Giao dịch (FR-11); theo quyền xem của người xem, nên không gồm Chi trong Tài khoản riêng của người khác (FR-13).
- Ngân sách của Kỳ trước được sao làm mặc định cho Kỳ mới; phần dư hoặc phần vượt không chuyển sang Kỳ sau (Chuyển Ngân sách dư/vượt thuộc Ngân sách nâng cao, FR-27; khác Carry-over ở FR-54). `[ASSUMPTION]`

#### FR-27: Báo cáo nâng cao (F14) — P3
Thành viên có thể so sánh chi tiết các Kỳ theo từng Danh mục và xuất báo cáo PDF; Chủ hộ có thể dùng Ngân sách nâng cao (§3).
- **So sánh chi tiết các Kỳ:** một bảng đặt mọi Danh mục qua N Kỳ cạnh nhau, có chênh lệch số tiền và phần trăm giữa các Kỳ. Phần này khác biểu đồ xu hướng của một Danh mục ở FR-24 (Miễn phí). `[ASSUMPTION: nội dung so sánh — Q4]`
- Xu hướng nhiều khoảng (FR-24), cách xem Tháng so các tháng theo tổng (FR-25) và xuất Excel (FR-31) là Miễn phí và đã chuyển khỏi FR-27, theo Money Manager.
- File PDF chỉ chứa dữ liệu người xuất được xem (FR-13).
- `[ASSUMPTION: thuộc Gói trả phí như tài liệu gốc — chờ xác nhận, Q4]`

### 4.8 Thông báo nhắc

**Mô tả:** Nhắc đúng lúc để sổ không bị sót. Nhắc ghi sổ hằng ngày (FR-56) có từ P1 như Money Manager; nhắc Giao dịch định kỳ và cảnh báo Ngân sách từ P2. Realizes UJ-5. `[ASSUMPTION: FR-28, FR-29 — tài liệu kỹ thuật có dịch vụ đẩy thông báo nhưng chưa định nghĩa thông báo nào]`

#### FR-56: Nhắc ghi sổ hằng ngày
Chủ hộ và Người ghi có thể bật nhắc ghi sổ hằng ngày vào giờ tự chọn; mặc định tắt. (Theo Money Manager.)
- Cài đặt theo từng Người dùng và từng thiết bị. `[ASSUMPTION: theo thiết bị]`
- **App Android:** nhắc là thông báo cục bộ hẹn giờ trên thiết bị, chạy cả khi mất mạng.
- **Bản web (kể cả iPhone), có từ P1 ở mức cố gắng:** trình duyệt không tự hẹn giờ được khi trang đã đóng, nên nhắc là thông báo đẩy gửi qua mạng từ máy chủ. Nhắc chỉ tới khi thiết bị có mạng lúc đến giờ và Người dùng đã cho phép thông báo; trên iPhone, chỉ khi bản web đã được thêm vào màn hình chính (iOS 16.4 trở lên). Trình duyệt có thể trễ hoặc không hiện; app không hứa nhắc luôn tới. Chi tiết ở [addendum.md](addendum.md) §10. `[ASSUMPTION: có nhắc trên bản web ở P1]`
- Nội dung nhắc không chứa số tiền, tên Tài khoản tiền hay tên Quỹ (FR-13); theo Ngôn ngữ giao diện (FR-43). Chạm vào nhắc mở form ghi Giao dịch.
- Trên app Android, nhắc có thêm nút "Ghi ngay" mở form ghi Chi (quyết định của chủ sản phẩm, 07/12/2026). Như mọi lối tắt ghi nhanh (FR-22), nút chỉ mở form; khoá app bật thì mở khoá trước.

#### FR-28: Nhắc Giao dịch định kỳ — P2
Thành viên nhận thông báo đẩy trước ngày đến hạn của Giao dịch định kỳ (mặc định trước 1 ngày, tắt được).

#### FR-29: Cảnh báo Ngân sách — P2
Chủ hộ và Người ghi nhận thông báo khi số đã chi của một Danh mục đạt 80% và 100% Ngân sách (tắt được). Số đã chi tính theo quyền xem của người nhận (FR-13, FR-26).
- Nội dung thông báo không hiện số tiền trên màn hình khoá nếu khoá app (FR-2) đang bật.

### 4.9 Dữ liệu của người dùng: nhập, xuất, xoá

**Mô tả:** Người dùng mang dữ liệu vào và mang ra được; xoá được khi muốn. Một phần là yêu cầu pháp lý (§7). Realizes UJ-1, UJ-3.

#### FR-30: Nhập từ Money Manager (F15)
Chủ hộ có thể nhập dữ liệu Money Manager (Realbyte) từ một trong hai nguồn: file xuất Excel, hoặc file sao lưu `.mmbak` (thêm 11/12/2026, Sprint Change Proposal 11/12/2026): Tài khoản tiền, Danh mục, Giao dịch.
- Trước khi ghi, app hiện bản xem trước, số dòng hợp lệ, và từng dòng lỗi với lý do.
- Danh mục/Tài khoản tiền chưa có được đề xuất tạo mới hoặc ánh xạ vào cái có sẵn. Một tài khoản của Money Manager ánh xạ được thành Quỹ chung (FR-13). `[ASSUMPTION]`
- Nhập lại cùng một file không tạo Giao dịch trùng. `[ASSUMPTION]`
- **Được nhập** (theo file xuất thật của Money Manager Android 4.13.3, 06/12/2026; định dạng ở `docs/money-manager-export-format.md`): file chỉ có một bảng Giao dịch. Nhập được tên Tài khoản tiền, Danh mục và Danh mục con đã dùng, Thu, Chi, Chuyển khoản, điều chỉnh số dư (thành Giao dịch điều chỉnh, FR-8), ghi chú, ngày giờ, tiền tệ và số tiền theo Tiền chính (suy ra tỷ giá, FR-11). Mỗi Chuyển khoản là **một** dòng trong file (Tài khoản tiền đích nằm ở cột Danh mục) và thành một Chuyển khoản nội bộ, bỏ qua Danh mục (FR-14).
- **File không có, khai trong bản xem trước:** loại, nhóm, tiền tệ (khi không chắc) và Tính vào tổng của từng Tài khoản tiền; số dư ban đầu (Chủ hộ nhập Số dư đang thấy ở Money Manager, app tính ra số dư ban đầu). File cũng không có phí Chuyển khoản, số tiền âm hay dấu Trả góp: phí cũ và khoản Chi trả góp vào sổ đúng như đã ghi ở Money Manager, là khoản Chi thường. `[ASSUMPTION: cách khai Tài khoản tiền và số dư ban đầu]`
- **Không nhập được, khai lại bằng tay sau khi nhập:** cài đặt thẻ tín dụng (Tài khoản tiền thanh toán, ngày chốt sao kê, ngày thanh toán), Tính vào tổng, Chuyển khoản tính như Chi, kế hoạch Trả góp đang chạy (n và số phần đã trả), Giao dịch định kỳ, Ngân sách, Ghi chú theo ngày, ảnh, Mẫu giao dịch. Sau khi nhập, app hiện danh sách việc cần khai lại này. `[ASSUMPTION: file xuất của Money Manager không chứa các phần này]`
- **Nguồn file sao lưu `.mmbak`** (định dạng ở `docs/money-manager-backup-format.md`, rút từ file sao lưu thật ngày 10/12/2026): file là cơ sở dữ liệu SQLite của Money Manager, đọc chỉ-đọc **trên máy**, không bao giờ gửi lên máy chủ. File có đủ những gì file Excel thiếu, nên nhập được thêm:
  - Tiền tệ phụ kèm tỷ giá hiện hành; tiền tệ người dùng tự tạo không có mã ISO (ví dụ đơn vị vàng): trước Epic 16, Tài khoản tiền và Giao dịch bằng tiền tệ đó được giữ lại không nhập (mặc định) hoặc nhập theo giá trị Tiền chính; sau Epic 16 thành Loại vàng (FR-66). `[ASSUMPTION]`
  - Nhóm Tài khoản tiền và thứ tự; loại Tài khoản tiền theo loại nhóm; ẩn; Chuyển khoản tính như Chi; thẻ tín dụng (Tài khoản tiền thanh toán, ngày chốt sao kê, ngày thanh toán); thẻ ghi nợ và tài khoản liên kết. Tính vào tổng: file chưa chắc có, xem trước cho khai. `[ASSUMPTION]`
  - Cả cây Danh mục, kể cả Danh mục chưa dùng; Danh mục đã xoá ở Money Manager mà còn Giao dịch thì nhập thành Danh mục đã ẩn. `[ASSUMPTION]`
  - Chuyển khoản từ cặp dòng đi/đến thành **một** Chuyển khoản nội bộ, giữ số tiền hai phía khi khác tiền tệ; phí Chuyển khoản thành khoản Chi phí gắn với Chuyển khoản (FR-14); điều chỉnh số dư thành Giao dịch điều chỉnh (FR-8); Tag.
  - Số dư: file không lưu số dư nào; Số dư ở Money Manager là tổng các dòng, nên nhập đủ các dòng với số dư ban đầu 0 là khớp, Chủ hộ không phải gõ Số dư Money Manager (vẫn nhập được để đối chiếu). `[ASSUMPTION: Vuong kiểm tra với file thật]`
  - Cài đặt (ngày bắt đầu Kỳ, ngày đầu tuần, Carry-over, Danh mục con, màu Thu/Chi, màn mở đầu của Sổ) được **đề xuất**, Chủ hộ chọn áp dụng hay không; không tự áp.
  - Nhập lại không trùng nhờ ID dòng của Money Manager (UUID v5 từ ID đó, AD-7), kể cả khi nhập một bản sao lưu mới hơn: dòng đã nhập được bỏ qua, dòng mới được thêm. `[ASSUMPTION: dòng sửa ở Money Manager sau lần nhập đầu không được cập nhật]`
  - Danh sách việc cần khai lại chỉ còn những gì file sao lưu không có hoặc OurMoney chưa nhập: Trả góp đang chạy, Giao dịch định kỳ, Mẫu, Ngân sách, Ghi chú theo ngày (chỉ khi bảng tương ứng của file có dữ liệu), ảnh, và Tính vào tổng để kiểm lại. `[ASSUMPTION]`

#### FR-57: Nhập hàng loạt từ file Excel theo mẫu
Chủ hộ có thể tải file Excel mẫu trong app, điền Giao dịch vào đó (từ bất kỳ nguồn nào, không chỉ Money Manager) rồi nhập hàng loạt vào Hộ. (Theo Money Manager.)
- Mẫu có các cột: ngày giờ, loại (Thu, Chi, Chuyển khoản nội bộ), số tiền, tiền tệ, Tài khoản tiền, Tài khoản tiền đích, tỷ giá và số tiền đích (cho Chuyển khoản khác tiền tệ, FR-11), phí, Danh mục, Danh mục con, ghi chú, Tag. Không có cột Quỹ: Quỹ là một Tài khoản tiền (FR-13). Tên cột theo Ngôn ngữ giao diện (FR-43). `[ASSUMPTION: bộ cột của mẫu]`
- Xem trước, báo dòng hợp lệ và từng dòng lỗi kèm lý do, ánh xạ Danh mục/Tài khoản tiền và chống nhập trùng như FR-30.
- Cột Tài khoản tiền chỉ nhận Tài khoản tiền người nhập được xem, kể cả Tài khoản riêng của chính họ (FR-13). Ở dòng Chuyển khoản, cột Danh mục bị bỏ qua (FR-14).
- File Excel xuất từ OurMoney (FR-31) dùng cùng bộ cột với mẫu này, nên nhập lại được qua FR-57 (theo Money Manager, nơi file xuất và file mẫu nhập dùng chung định dạng). `[ASSUMPTION]`

#### FR-31: Xuất dữ liệu và xoá tài khoản (F08 + pháp lý + Google Play)
Mọi Thành viên có thể xuất dữ liệu Hộ mà mình được xem (FR-13), toàn bộ hoặc một khoảng thời gian, ra Excel, CSV hoặc JSON. Xuất Excel là Miễn phí, theo Money Manager (chuyển từ FR-27). `[ASSUMPTION: chọn khoảng thời gian khi xuất; mọi Thành viên, kể cả Người xem, đều xuất được như ở Money Manager]` Người dùng có thể tự xoá tài khoản của mình và dữ liệu đi kèm; Chủ hộ có thể xoá cả Hộ. Xoá tài khoản là **điều kiện bắt buộc để đưa app lên Google Play** (CR-10), nên có từ bản đầu tiên phát hành qua Google Play.

**Xuất dữ liệu**
- Mọi định dạng tuân theo quy tắc riêng tư của Tài khoản riêng (FR-13): file chỉ chứa Tài khoản riêng của chính người xuất; Chuyển khoản vào/ra Tài khoản riêng của người khác ghi "Tài khoản riêng". Vì vậy không ai, kể cả Chủ hộ, xuất được Tài khoản riêng của người khác.
- File Excel và CSV dùng tên cột theo Ngôn ngữ giao diện (FR-43); file Excel dùng cùng bộ cột với file mẫu nhập (FR-57).
- File JSON dùng tên trường kỹ thuật cố định, không theo ngôn ngữ, kèm phiên bản định dạng, để khôi phục được (FR-49) dù người xuất và người khôi phục dùng ngôn ngữ khác nhau.
- File xuất gồm cả Ghi chú theo ngày (FR-55), Trả góp (FR-53) và cài đặt Tài khoản tiền (loại, kể cả Quỹ; nhóm; Tính vào tổng; Chuyển khoản tính như Chi; cài đặt thẻ). `[ASSUMPTION]`

**Xoá tài khoản**
- **Hai đường vào:** (1) trong app, ở Cài đặt → Tài khoản, tìm được không quá 3 lần chạm từ màn hình chính; (2) trên bản web (FR-21), qua một link công khai không cần cài app — người đã gỡ app vẫn đăng nhập và xoá được. Link này được khai báo trong mục An toàn dữ liệu (Data safety) trên Google Play.
- Người dùng tự hoàn tất việc xoá, không phải gửi email hay liên hệ hỗ trợ. Xoá được xác nhận hai bước.
- Xoá là xoá thật tài khoản đăng nhập và dữ liệu cá nhân đi kèm, không phải chỉ vô hiệu hoá hay tạm khoá. Dữ liệu đang dùng bị xoá ngay khi hoàn tất; bản sao lưu ở máy chủ còn giữ dữ liệu đã xoá tối đa 14 ngày (kiến trúc AD-16, giải Q7). Chính sách bảo mật công bố đúng thời hạn này.
- Dữ liệu được giữ lại sau khi xoá (vì nghĩa vụ pháp lý hoặc vì thuộc Hộ còn Thành viên khác) và thời hạn giữ được nêu rõ trên màn hình xác nhận và trong chính sách bảo mật.
- Người dùng bị xoá không còn trong Hộ nào; Giao dịch họ tạo trong Hộ còn Thành viên khác vẫn ở lại Hộ nhưng tên Người tạo đổi thành "Thành viên cũ". Tài khoản riêng của họ xử lý như khi rời Hộ (FR-6). `[ASSUMPTION]`
- Hộ mà người xoá là Thành viên duy nhất bị xoá cùng tài khoản.
- Chủ hộ của một Hộ còn Thành viên khác **không bị chặn xoá tài khoản**: ngay trong luồng xoá, app yêu cầu chọn Chủ hộ mới; nếu bỏ qua, quyền Chủ hộ chuyển cho Người ghi vào Hộ sớm nhất, không có Người ghi thì cho Thành viên vào Hộ sớm nhất; Thành viên trẻ em không bao giờ được chọn (FR-47). `[ASSUMPTION]`
- Người dùng đang là người mua Gói trả phí: trước khi xoá, app nhắc rằng gói đăng ký phải tự huỷ trên Google Play/App Store (app không huỷ thay được) và mở trang quản lý gói của cửa hàng. Khi tài khoản bị xoá, Hộ đang được áp Gói đó về Gói Miễn phí theo FR-34.
- Rút lại đồng ý xử lý dữ liệu (CR-1) được xử lý như yêu cầu xoá tài khoản, qua cùng màn hình xác nhận hai bước. `[ASSUMPTION]`
- Từ P3, app iOS có cùng luồng xoá trong app theo yêu cầu của App Store.

#### FR-49: Khôi phục từ file xuất của OurMoney — P2
Chủ hộ có thể tạo Hộ mới từ file JSON do OurMoney xuất (FR-31), để khôi phục hoặc chuyển dữ liệu. `[ASSUMPTION: tính năng mới — xử lý phàn nàn "sao lưu và khôi phục khó hiểu" về app gốc]`
- Khôi phục luôn vào một Hộ mới, không trộn vào Hộ đang có, để không sinh Giao dịch trùng. `[ASSUMPTION]`
- Trước khi ghi, app hiện bản xem trước như FR-30; file hỏng hoặc khác phiên bản định dạng được báo lỗi rõ.
- Thành viên không được khôi phục theo; Giao dịch giữ tên Người tạo dạng chữ, và Chủ hộ mời lại Thành viên qua Lời mời (FR-4). `[ASSUMPTION]`
- File chỉ có những gì người xuất được xem (FR-31): Tài khoản riêng của chính người xuất trở thành Tài khoản riêng của người khôi phục; Tài khoản riêng của người khác không có trong file, nên Hộ mới chỉ thấy các Chuyển khoản vào/ra của chúng, phía Quỹ ghi "Tài khoản riêng" và không mở được, giống Tài khoản riêng của Thành viên đã rời Hộ (FR-6). `[ASSUMPTION]`
- Người dùng không cần tự giữ file này để dữ liệu an toàn: dữ liệu đã được sao lưu ở máy chủ (NFR-9).

### 4.10 Làm quen lần đầu — P2

**Mô tả:** App gốc bị chê "khó làm quen, không có hướng dẫn". OurMoney dẫn người mới tới Giao dịch đầu tiên nhanh nhất có thể. Realizes UJ-1. `[ASSUMPTION: cả tính năng — tài liệu gốc chưa có]`

#### FR-32: Luồng làm quen
Người dùng mới được dẫn qua: tạo Hộ hoặc nhập Lời mời → (tuỳ chọn) nhập từ Money Manager → tạo Tài khoản tiền đầu tiên → ghi Giao dịch đầu tiên → mời Thành viên.
- Mỗi bước bỏ qua được và làm lại được sau trong cài đặt.
- Người được mời vào Hộ có sẵn dữ liệu thì bỏ qua các bước tạo Hộ và Tài khoản tiền.

### 4.11 Gói trả phí và quảng cáo — P3

**Mô tả:** Hai nguồn thu, cùng ra ở P3: quảng cáo ở Gói Miễn phí (app mobile; bản web chỉ banner, thêm 29/12/2026), và Gói trả phí (Premium, AI Ultra Plus) do một Thành viên mua rồi áp cho một Hộ. P1–P2 không có quảng cáo và chưa bán Gói trả phí. Chi tiết khác biệt Gói ở §5. Realizes UJ-4, UJ-6.

#### FR-33: Mua Gói trả phí (F12) — P3
Chủ hộ và Người ghi (kể cả Người ghi tạm khoá, FR-5) có thể mua Premium hoặc AI Ultra Plus qua Google Play hoặc App Store, theo tháng hoặc theo năm, áp cho một Hộ mình chọn, và nâng/hạ giữa hai Gói này.
- Lúc mua, người mua chọn một Hộ mà mình đang là Chủ hộ hoặc Người ghi để áp Gói. Mỗi Gói trả phí áp cho đúng một Hộ tại một thời điểm.
- Người mua chuyển được Gói sang một Hộ khác của mình bất cứ lúc nào; Hộ mới có Gói ngay, Hộ cũ về Gói Miễn phí ngay theo FR-34.
- Gói đi theo người mua: người mua rời Hộ hoặc bị xoá khỏi Hộ (FR-6), hay xoá tài khoản (FR-31), thì Hộ đó mất Gói ngay và về Gói Miễn phí theo FR-34. Người mua chọn Hộ khác của mình để áp; trong lúc chưa chọn, Gói ở trạng thái chưa áp. `[ASSUMPTION: trạng thái chưa áp]`
- Nếu Hộ đã có Gói trả phí đang áp, app cảnh báo Thành viên khác trước khi thanh toán, nói rõ Gói nào, ai mua, ngày hết hạn. Nếu Hộ vẫn được áp hai Gói, Hộ hưởng Gói cao hơn; khi một Gói rời đi hoặc hết hạn, Hộ giữ Gói còn lại. `[ASSUMPTION]`
- Nâng từ Premium lên AI Ultra Plus có hiệu lực ngay; hạ xuống có hiệu lực từ chu kỳ thanh toán sau, theo quy tắc của cửa hàng. `[ASSUMPTION]`
- Gói trả phí áp dụng cho mọi Thành viên của Hộ trên mọi thiết bị, kể cả bản web, trong vòng 1 phút sau khi thanh toán thành công hoặc sau khi chuyển Gói.
- Quyền lợi Gói do máy chủ quyết định sau khi xác minh với cửa hàng; app không tự mở Gói trả phí. Ngoài mua qua cửa hàng, Gói còn đến từ quà tặng của OurMoney và mã ưu đãi (FR-69); mọi nguồn theo cùng quy tắc áp cho Hộ của FR-33 và FR-34.
- Chỉ người mua huỷ hoặc gia hạn được, qua cửa hàng. Người mua khôi phục được giao dịch mua trên thiết bị mới.
- Mọi Thành viên thấy Gói đang áp, người mua và ngày hết hạn trong cài đặt Hộ.
- Người mua bị đổi Vai trò thành Người xem vẫn giữ Gói đang áp cho Hộ đó. `[ASSUMPTION]`

#### FR-34: Hộ mất Gói trả phí — P3
Khi Gói trả phí đang áp cho Hộ hết hạn mà không gia hạn, hoặc rời Hộ cùng người mua (FR-33), Hộ trở về Gói Miễn phí mà không mất dữ liệu — trừ khi Hộ còn Gói trả phí khác đang áp. Hết hạn có hiệu lực khi hết chu kỳ thanh toán; rời Hộ, chuyển Gói hoặc xoá tài khoản có hiệu lực ngay.
- Không Thành viên nào bị xoá khỏi Hộ.
- Nếu Hộ có hơn 1 Người ghi, Chủ hộ chọn một Người ghi giữ quyền ghi; những Người ghi còn lại thành Người ghi tạm khoá (§3) cho đến khi Hộ có Gói trả phí trở lại.
- Chủ hộ chọn được từ khi app báo Gói sắp hết hạn (7 ngày trước), hoặc ngay khi Hộ mất Gói vì lý do khác, và đổi lựa chọn được bất cứ lúc nào sau đó. Khi Chủ hộ chưa chọn, Người ghi vào Hộ sớm nhất giữ quyền ghi. Khi Người ghi đang giữ quyền ghi rời Hộ, Người ghi tạm khoá vào Hộ sớm nhất có lại quyền ghi. `[ASSUMPTION]`
- Người ghi tạm khoá không chiếm chỗ Người xem. Chủ hộ có thể đổi Người ghi tạm khoá thành Người xem nếu còn chỗ (FR-6).
- Hộ có Người ghi tạm khoá hoặc đang vượt giới hạn Gói Miễn phí (§5, FR-4) vẫn giữ mọi Thành viên nhưng không mời thêm được ai đến khi có Gói trả phí trở lại hoặc tự giảm về đúng giới hạn.
- Quỹ chung vượt giới hạn xử lý theo FR-13. Ảnh đã tải vẫn giữ; ảnh mới bị chặn khi Hộ vượt dung lượng ảnh của Gói Miễn phí (FR-19). `[ASSUMPTION]`
- Hạn mức Lượt AI về mức Miễn phí từ lần đặt lại kế tiếp (00:00 giờ Việt Nam, FR-40). `[ASSUMPTION]`
- Quảng cáo xuất hiện lại (FR-35).

#### FR-35: Quảng cáo (F11) — P3
Gói Miễn phí trên app mobile hiển thị quảng cáo không cá nhân hoá. Thời điểm ra mắt: §9.3. Vị trí, tần suất và các lần không bao giờ hiện quảng cáo dưới đây là quyết định của chủ sản phẩm, 11/12/2026, chọn từ mockup [free-plan-ads](../../ux-designs/ux-our-money-management-2026-11-24/mockups/free-plan-ads.html) (sprint-change-proposal-2026-12-11-ads.md). Quảng cáo là phần riêng của OurMoney, không theo Money Manager.
- Không có quảng cáo nào chắn luồng ghi Giao dịch (từ lúc mở form tới lúc lưu xong). Màn nhập liệu (form ghi Giao dịch, bàn phím số và máy tính, bảng chọn Danh mục, các form khác) không bao giờ có quảng cáo.
- **Bốn vị trí, không vị trí nào khác:**
  1. **Trang chủ:** đã bỏ cùng Trang chủ (chủ sản phẩm, 31/12/2026); không còn thẻ quảng cáo ở đây. Thẻ native chỉ ở Sổ, có nhãn "QC", viền đứt và nút ✕; ✕ ẩn thẻ 24 giờ trên máy đó.
  2. **Sổ:** thẻ quảng cáo native giữa hai khối ngày, khoảng một thẻ sau mỗi 8 ngày có Giao dịch, tối đa 3 thẻ trong một Kỳ đang xem; không bao giờ nằm trong một khối ngày. Viền đứt và nhãn "QC" để không ai nhầm với một Giao dịch.
  3. **Banner:** một banner mỏng thích ứng (khoảng 50 dp) cố định ngay trên thanh điều hướng dưới, **chỉ** ở các màn xem: Báo cáo, Tài khoản tiền, danh sách Kỳ của Sổ (cách xem Tuần, Tháng). Banner ẩn khi bàn phím đang mở và khi màn khoá app đang hiện.
  4. **Video toàn màn sau khi lưu:** chỉ sau khi lưu một Giao dịch **mới** từ form ghi trong app. Trình tự: snackbar "Đã lưu" (khoảng 0,8 giây) → về màn trước → đôi khi mới có video toàn màn, bỏ qua được sau 5 giây, luôn đóng được. Tối đa 1 lần mỗi 4 lần lưu, cách nhau ít nhất 10 phút, tối đa 4 lần mỗi ngày. **Không bao giờ** hiện: trong 3 ngày đầu sau khi Hộ được tạo; khi bấm "Lưu & tiếp" (nếu form có nút này); khi ghi từ widget hay từ lối tắt ghi nhanh ngoài app (FR-22); khi đang nhập file (FR-30, FR-57); khi sửa hay xoá; khi đang offline.
- Mọi thẻ quảng cáo có một liên kết nhỏ "Bỏ quảng cáo" mở màn Gói (FR-33).
- Quảng cáo không tải được (bị chặn, offline, mạng quảng cáo không có quảng cáo) thì vị trí đó biến mất, không để chỗ trống; app không thử lại liên tục và không bao giờ chờ quảng cáo mới cho người dùng đi tiếp.
- Quảng cáo chỉ tải sau khi Người dùng đã đồng ý xử lý dữ liệu (CR-1); khi chưa có đồng ý cho quảng cáo cá nhân hoá, quảng cáo là không cá nhân hoá. Ở P3 mọi yêu cầu quảng cáo đều không cá nhân hoá (CR-4). `[ASSUMPTION: chưa có mục đích đồng ý "quảng cáo cá nhân hoá"; mở thì phải sửa CR-4 — Q-ADS-1]`
- Định dạng: thẻ native, banner, video toàn màn sau khi lưu (như trên) và video có thưởng do Người dùng tự chọn (FR-40). Không có quảng cáo bật ra khi mở app, khi chuyển tab hay khi rời app.
- Vị trí và tần suất quảng cáo chỉnh từ xa, không cần phát hành app (FR-36); các con số trên là mặc định. `[ASSUMPTION: chỉnh từ xa từng con số]`
- **Bản web có quảng cáo Google AdSense** (quyết định của chủ sản phẩm, 29/12/2026, thay cho "không có quảng cáo trên bản web"; [sprint-change-proposal-2026-12-29-web-ads.md](../../sprint-change-proposal-2026-12-29-web-ads.md)). Chỉ banner mỏng ở ba màn của banner; không có thẻ native, video toàn màn hay video có thưởng. Công tắc riêng, mặc định tắt. Chỉ tải mã quảng cáo khi Người dùng đã đồng ý với điều khoản có nêu quảng cáo web (phiên bản 2 trở lên), và không tải cho Hộ đã bật Ăn uống (CR-12) hay chưa biết có bật hay không.
- **Miễn quảng cáo cho một số tài khoản:** tặng Gói trả phí (FR-69, FR-71); áp cho cả Hộ. Hộ được miễn không tải mã quảng cáo trên bản web.
- Không có quảng cáo khi Hộ có Gói trả phí; Thành viên trẻ em (FR-47) không bao giờ thấy quảng cáo.
- OurMoney không tự gửi dữ liệu chi tiêu cho mạng quảng cáo (§7). **Ngoại lệ đã chấp nhận trên bản web (29/12/2026):** mã AdSense chạy trong trang và có khả năng đọc nội dung trang và dữ liệu app lưu trong trình duyệt; OurMoney không ngăn được, nên không cam kết điều này trên bản web và phải nói rõ ở màn đồng ý và chính sách bảo mật (CR-2). OurMoney không bao giờ gửi số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ, Hộ hay Thành viên.
- Điều kiện trước khi bật: `app-ads.txt` trên website (FR-48).

#### FR-69: Nguồn quyền lợi Gói: mua, tặng, mã ưu đãi — P3
Gói trả phí của một Hộ đến từ một trong ba nguồn: **mua** qua cửa hàng (FR-33), **tặng** do người vận hành OurMoney cấp từ trang quản trị (FR-71), hoặc **mã ưu đãi** Người dùng nhập (FR-70). Quyết định của chủ sản phẩm, 11/12/2026: gia đình chủ sản phẩm dùng Premium miễn phí, và thỉnh thoảng tặng Premium trong các đợt khuyến mãi; quà tặng cấp và thu hồi được từ trang quản trị.
- Quà tặng và mã ưu đãi thuộc về một Người dùng, như Gói mua: người nhận áp cho một Hộ mình là Chủ hộ hoặc Người ghi; chỉ có một Hộ như vậy thì tự áp; rời Hộ hay xoá tài khoản thì Hộ mất Gói đó theo FR-34. `[ASSUMPTION: cùng quy tắc "Gói đi theo người mua" — Q-ADM-2]`
- Quà tặng có thời hạn (1, 3, 12 tháng) hoặc trọn đời, luôn kèm lý do; mã ưu đãi luôn có thời hạn.
- Hộ được áp nhiều nguồn cùng lúc hưởng Gói cao nhất đang còn hiệu lực; một nguồn hết hạn hay bị thu hồi thì Hộ giữ nguồn còn lại (như FR-33).
- Người vận hành thu hồi được quà tặng hay mã ưu đãi đã đổi khi phát hiện gian lận (FR-71); Hộ về Gói còn lại hoặc Gói Miễn phí theo FR-34, có hiệu lực trong vòng 1 phút. Gói mua qua cửa hàng thì OurMoney không tự thu hồi: hoàn tiền hay thu hồi làm trên Google Play Console hoặc RevenueCat, máy chủ nhận kết quả qua cửa hàng.
- Mọi Thành viên thấy Gói đang áp, **nguồn** (Mua, Quà tặng, Mã ưu đãi) và ngày hết hạn trong cài đặt Hộ; người nhận thấy quà tặng và mã của mình kể cả khi chưa áp.

#### FR-70: Mã ưu đãi — P3
Người dùng nhập một mã ưu đãi để nhận Premium có thời hạn cho một Hộ (FR-69). Quyết định của chủ sản phẩm, 11/12/2026 (tặng trong khuyến mãi); cách làm dưới đây là `[ASSUMPTION]`.
- Người vận hành tạo mã theo **lô** trên trang quản trị: tiền tố, số mã, thời hạn Premium, hạn đổi mã, số lần dùng tối đa mỗi mã; mỗi tài khoản chỉ đổi được một mã trong một lô. Tắt được cả lô hay từng mã.
- Ô nhập mã chỉ có trên bản web và app Android. App iOS (P3 trở đi) **không** có ô nhập mã và không có link ra ngoài để đổi mã, theo quy định 3.1.1 của App Store; trên iOS chỉ dùng Offer Codes của Apple. Gói đã đổi trên web hay Android vẫn áp cho Hộ trên mọi thiết bị, kể cả iOS.
- Nhập sai nhiều lần bị tạm chặn; mã đã dùng hết, hết hạn hay bị tắt báo lý do rõ ràng, không lộ mã khác.
- Cần mạng.

#### FR-71: Trang quản trị và thống kê sử dụng — P3
Người vận hành OurMoney (chủ sản phẩm và người được cấp quyền) có một trang quản trị trên bản web để xem thống kê sử dụng đơn giản và quản lý Gói. Quyết định của chủ sản phẩm, 11/12/2026: có trang quản trị với số người dùng, thời lượng sử dụng và tần suất dùng app; cấp và thu hồi Premium; thu hồi Premium khi phát hiện gian lận. Màn và con số cụ thể là `[ASSUMPTION]`.
- **Thống kê:** tổng Người dùng, tổng Hộ, Người dùng mới mỗi ngày; số người dùng hằng ngày, 7 ngày, 30 ngày và tỷ lệ ngày/30 ngày; số ngày dùng trong 30 ngày gần nhất theo nhóm (1, 2–7, 8–20, 21+); tỷ lệ theo nền tảng; số Hộ có Premium theo nguồn. Thời lượng sử dụng lấy từ Analytics, chỉ gồm người đã đồng ý Analytics (CR-1); trang quản trị dẫn tới công cụ Analytics thay vì tính lại.
- **Người dùng:** tìm theo email; xem ngày tạo, ngày dùng gần nhất, số ngày dùng trong 30 ngày, nền tảng, Gói và nguồn, hạn, dấu hiệu gian lận. Hành động: tặng Premium (1, 3, 12 tháng hoặc trọn đời, kèm lý do), thu hồi quà tặng hay mã ưu đãi, khoá và mở khoá tài khoản, chặn đổi mã.
- **Mã ưu đãi:** tạo lô, xem lần đổi, tắt lô hay từng mã (FR-70).
- **Dấu hiệu gian lận:** máy chủ tự đánh dấu (nhiều tài khoản đổi mã từ cùng một thiết bị, đổi mã dồn dập, kiểm tra ứng dụng thất bại khi đổi mã, hoàn tiền sau khi đã dùng); người vận hành xem và tự quyết định, không có gì tự thu hồi. `[ASSUMPTION: không tự thu hồi]`
- Người vận hành **không bao giờ** xem được dữ liệu sổ của Hộ nào: số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ. Tên Hộ cũng không hiện `[ASSUMPTION]`.
- Mọi thao tác quản trị được ghi lại (ai, lúc nào, với ai, lý do); không ai xoá được bản ghi đó.
- Quyền quản trị chỉ cấp bằng công cụ nội bộ, không cấp được từ trong app; người không có quyền không thấy lối vào.

### 4.12 Điều khiển từ xa

**Mô tả:** Chủ sản phẩm điều chỉnh hành vi app mà không cần phát hành lại.

#### FR-36: Cấu hình từ xa
Chủ sản phẩm có thể bật/tắt tính năng, chỉnh giới hạn từng Gói (số Thành viên, số Quỹ chung, dung lượng ảnh, Lượt AI mỗi ngày), bật/tắt từng vị trí quảng cáo và tần suất quảng cáo (FR-35, từ P3), và đặt phiên bản app tối thiểu.
- App dưới phiên bản tối thiểu hiện màn hình bắt buộc cập nhật, không cho ghi tiếp.

#### FR-61: Thông báo chung từ OurMoney
Chủ sản phẩm (người vận hành OurMoney) gửi được thông báo tới mọi người dùng mà không cần phát hành app hay dựng máy chủ riêng, để báo tin mới và chạy ưu đãi có thời hạn (flash sale) cho Gói trả phí (FR-33, từ P3). (Quyết định của chủ sản phẩm, 08/12/2026.)
- **Thông báo đẩy:** mọi thiết bị đã đăng nhập (app Android; bản web qua Web Push, ở mức cố gắng như FR-56) nhận thông báo chung theo Ngôn ngữ giao diện (FR-43). Chủ sản phẩm soạn và hẹn giờ trên công cụ gửi thông báo của Firebase; môi trường thử (`dev`) và thật (`prod`) tách riêng. Trên app Android, thông báo chung nằm ở kênh thông báo riêng "Thông báo chung", tách khỏi nhắc ghi sổ và thông báo ghi nhanh.
- Người dùng tắt được thông báo đẩy chung trong Cài đặt ("Thông báo từ OurMoney"), theo từng thiết bị; mặc định bật. `[ASSUMPTION: mặc định bật]` App không tự xin quyền thông báo chỉ để nhận thông báo chung; quyền được xin theo cùng cách với nhắc ghi sổ (FR-56), khi Người dùng bật công tắc.
- **Banner trong app:** banner đóng được ở đầu Sổ, cấu hình từ xa (FR-36): tiêu đề, nội dung, nút hành động tuỳ chọn, thời điểm bắt đầu và kết thúc, nhóm nhận (mọi người, Hộ ở Gói Miễn phí, Hộ có Gói trả phí). `[ASSUMPTION: ba nhóm nhận]` Banner tới cả người đã tắt thông báo và người dùng bản web chưa nhận được thông báo đẩy (iPhone chưa thêm vào màn hình chính). Đóng một banner thì banner đó không hiện lại trên thiết bị đó. Banner không bao giờ chặn việc ghi Giao dịch; khi mất mạng, app dùng cấu hình đã nhận gần nhất.
- Chạm thông báo đẩy hay nút của banner chỉ mở một màn trong app thuộc danh sách cho phép (Sổ, Báo cáo, Tài khoản, màn Gói trả phí kèm ưu đãi đang chạy); màn khác hoặc màn chưa có thì về Sổ. Không mở trang web ngoài app.
- Nội dung là chữ thường, có giới hạn độ dài, giống nhau cho mọi người nhận, nên không bao giờ chứa dữ liệu sổ của ai (số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ hay Hộ). Giá và mức giảm của Gói trả phí thì được ghi.
- Mọi Vai trò đều nhận, kể cả Người xem và Người ghi tạm khoá.
- Thống kê sử dụng (chỉ khi Người dùng đã đồng ý, CR-1) chỉ mang mã của thông báo: banner hiện, banner bị đóng, nút được chạm, thông báo đẩy được mở.

### 4.13 Trợ lý AI — P3

**Mô tả:** Chủ hộ và Người ghi ghi Giao dịch bằng câu nhắn tự nhiên (tiếng Việt hoặc tiếng Anh, FR-46) hoặc ảnh hoá đơn. Trợ lý AI hiểu số tiền viết kiểu đời thường ("20k", "1tr2", "50 nghìn"), suy ra loại Giao dịch, Danh mục, Tài khoản tiền (kể cả Quỹ), thời gian, rồi trả về Giao dịch đề xuất. **Không có gì vào sổ khi Người dùng chưa xác nhận.** Số Lượt AI mỗi ngày tuỳ Gói. Trợ lý AI cần mạng; khi mất mạng, app mở form ghi tay. Người xem và Người ghi tạm khoá không dùng Trợ lý AI vì không có quyền ghi. Tính năng này đổi so với tài liệu kỹ thuật (vốn loại tính năng AI phân loại giao dịch) theo quyết định của chủ sản phẩm. Realizes UJ-6.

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
- Gói Miễn phí trên app mobile: Người dùng có thể tự chọn xem một video có thưởng để Hộ nhận thêm Lượt AI trong ngày (mặc định +5 mỗi lần, tối đa 3 lần mỗi ngày). Thưởng chỉ được cộng khi máy chủ nhận xác nhận từ mạng quảng cáo, nên chặn quảng cáo hay sửa app không có thưởng. Không có ở bản web, ở Gói trả phí, hay với Thành viên trẻ em. (Quyết định của chủ sản phẩm, 11/12/2026.) `[ASSUMPTION: số lần mỗi ngày]`
- AI Ultra Plus có ngưỡng sử dụng hợp lý chống lạm dụng (Q10); vượt ngưỡng thì tạm chậm lại chứ không chặn hẳn. Hành vi "chậm lại" cụ thể được chốt cùng Q10. `[ASSUMPTION]`
- Hạn mức từng Gói chỉnh từ xa được (FR-36). Các con số trên là tạm thời cho tới khi có ước tính chi phí mỗi Lượt AI (§5).

#### FR-41: Đề xuất theo thói quen của Hộ
Trợ lý AI dùng Danh mục, Tài khoản tiền và Mẫu giao dịch của chính Hộ khi đề xuất, không tự tạo Danh mục mới. Tài khoản tiền chỉ gồm những cái người nhắn được xem: Quỹ chung và Tài khoản riêng của chính người nhắn, không gồm Tài khoản riêng của người khác (FR-13). Giao dịch đề xuất là Chuyển khoản thì không có Danh mục (FR-14).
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
- Mọi chữ do app tạo ra đều theo ngôn ngữ đã chọn: màn hình, thông báo lỗi, thông báo đẩy và nhắc (FR-28, FR-29, FR-56), email, luồng làm quen (FR-32), màn hình đồng ý và chính sách bảo mật (CR-1, CR-2), file xuất (tên cột trong FR-31) và file Excel mẫu (FR-57).
- Bản web dùng cùng lựa chọn ngôn ngữ với app.
- Từ P2, trang giới thiệu trên Google Play/App Store có cả hai ngôn ngữ.

#### FR-44: Dữ liệu người dùng không bị dịch
Tên Danh mục, Tài khoản tiền, Quỹ, Mẫu giao dịch, ghi chú là dữ liệu của Hộ, hiện đúng như người tạo đã nhập, không tự dịch khi đổi ngôn ngữ.
- Bộ Danh mục mặc định của Hộ mới (FR-3, FR-12) được tạo theo ngôn ngữ của người tạo Hộ; sau đó là dữ liệu của Hộ như mọi Danh mục khác. `[ASSUMPTION]`

#### FR-45: Định dạng theo ngôn ngữ
Số tiền và ngày giờ hiển thị theo quy ước của ngôn ngữ đã chọn (ví dụ `20.000 ₫` và `24/11/2026` ở tiếng Việt; `₫20,000` và `Nov 24, 2026` ở tiếng Anh), độc lập với Tiền chính của Hộ. Ngày đầu tuần không theo ngôn ngữ mà theo cài đặt của Hộ (FR-23).
- Ô nhập số tiền hiểu dấu phân cách theo Ngôn ngữ giao diện. Với tiền tệ không có phần thập phân (như VND), cả `.` và `,` đều là dấu phân cách hàng nghìn. Ô nhập luôn hiện số tiền đã hiểu trước khi lưu. `[ASSUMPTION]`
- Với tiền tệ có phần thập phân (như USD, EUR — FR-11): dấu thập phân theo Ngôn ngữ giao diện (tiếng Việt `,`, tiếng Anh `.`), dấu còn lại là phân cách hàng nghìn; số chữ số sau dấu thập phân không vượt số chữ số của tiền tệ đó. Ví dụ ở tiếng Việt, `1.500,5` USD là một nghìn năm trăm phẩy năm đô; ở tiếng Anh viết `1,500.5`. Hiển thị luôn đủ số chữ số của tiền tệ (`1.500,50 US$`). `[ASSUMPTION]`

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

### 4.16 Kết nối AI bên ngoài (MCP)

**Mô tả:** Thành viên nối OurMoney với AI của chính mình (ví dụ Claude) qua MCP (Model Context Protocol). AI đọc được sổ trong đúng phạm vi người đó được xem, và đề xuất thêm, sửa, xoá Giao dịch. **Không có gì vào sổ khi Thành viên chưa xác nhận trong app.** AI chạy bằng gói AI của người dùng, nên không tính Lượt AI (FR-40) và không phụ thuộc Gói của Hộ. Tính năng chỉ có ở OurMoney, không theo Money Manager. Quyết định của chủ sản phẩm, 06/12/2026.

#### FR-58: Kết nối và quyền truy cập
Thành viên tạo được kết nối cho AI của mình và thu hồi bất cứ lúc nào.
- Giai đoạn 1: **mã kết nối** (token) tạo trong app (S41), hiện **một lần**, có tên do người dùng đặt và hạn dùng (mặc định 90 ngày, tối đa 365). Tối đa 5 mã còn hiệu lực mỗi Thành viên mỗi Hộ. `[ASSUMPTION]`
- Giai đoạn 2: kết nối từ claude.ai (web, điện thoại) bằng cách đăng nhập OurMoney và bấm Cho phép (OAuth); kết nối này hiện cùng danh sách ở S41 và thu hồi được.
- Một kết nối thuộc về **một lần làm Thành viên** của một Hộ: chỉ thấy và đề xuất trong đúng phạm vi người đó có trong app (FR-5, FR-13). Người xem chỉ đọc; Người ghi tạm khoá chỉ đọc. `[ASSUMPTION]`
- Kết nối mất hiệu lực ngay khi Thành viên rời Hộ, bị xoá, xoá tài khoản, hoặc Hộ bị xoá.
- Chủ hộ bật/tắt MCP cho cả Hộ (mặc định **tắt**); chủ sản phẩm tắt được toàn hệ thống từ xa (FR-36). `[ASSUMPTION: mặc định tắt]`
- Lần đầu tạo kết nối, Thành viên được giải thích dữ liệu sổ sẽ đi tới nhà cung cấp AI mà họ chọn, ngoài kiểm soát của OurMoney, và phải đồng ý riêng (như CR-9).
- S41 hiện mỗi kết nối: tên, ngày tạo, lần dùng gần nhất, hạn dùng, ứng dụng AI (tên client tự khai).

#### FR-59: AI đọc sổ
Qua kết nối, AI đọc được: danh sách Tài khoản tiền (kể cả Quỹ chung và Tài khoản riêng của chính người đó), Danh mục, và Giao dịch trong một khoảng ngày.
- Phạm vi giống hệt những gì Thành viên đó thấy trong app; Tài khoản riêng của người khác chỉ hiện "Tài khoản riêng của <tên Thành viên>" ở phía Chuyển khoản, không có tên Quỹ, Số dư, hay Thu/Chi bên trong (FR-13).
- Không trả Số dư hay tổng đã tính sẵn; AI tự cộng từ Giao dịch. `[ASSUMPTION: bản đầu]`
- Không trả Giao dịch đã xoá, Lịch sử sửa, ảnh hoá đơn.
- Khoảng ngày tối đa 366 ngày mỗi lần đọc, có phân trang. `[ASSUMPTION]`

#### FR-60: AI đề xuất thay đổi, Thành viên xác nhận
AI tạo được đề xuất: thêm Giao dịch (Thu, Chi, Chuyển khoản), sửa một Giao dịch, xoá một Giao dịch.
- Đề xuất nằm trong hộp "Đề xuất từ AI" (S42) của **chính Thành viên sở hữu kết nối**, không ai khác thấy. Đầu Sổ hiện số đề xuất đang chờ.
- Mỗi đề xuất là một thẻ đủ trường, sửa được trên thẻ, với Xác nhận hoặc Bỏ (như FR-39). Xác nhận thì app ghi như Thành viên tự ghi: cùng quyền, cùng Lịch sử sửa, đồng bộ tới Hộ.
- Giao dịch thêm qua đề xuất mang nguồn "AI" và ghi người xác nhận; sửa và xoá qua đề xuất ghi nguồn "AI" trong Lịch sử sửa.
- AI chỉ dùng Tài khoản tiền và Danh mục có sẵn mà Thành viên được dùng; không tạo Tài khoản tiền, Danh mục, Quỹ mới. Đề xuất sửa/xoá chỉ cho Giao dịch Thành viên đó được sửa/xoá trong app.
- Giao dịch bị đổi sau khi AI đề xuất sửa/xoá: thẻ báo "Giao dịch đã đổi sau khi AI đề xuất" và hiện bản hiện tại để Thành viên xem lại trước khi xác nhận.
- Bản đầu không đề xuất: phí Chuyển khoản, Chuyển khoản khác tiền tệ, Trả góp, Giao dịch định kỳ, Tách Giao dịch, ảnh, điều chỉnh số dư, sửa hàng loạt. `[ASSUMPTION]`
- Đề xuất chưa xử lý tự huỷ sau 7 ngày. `[ASSUMPTION]`
- Giới hạn: tối đa 100 đề xuất đang chờ mỗi Thành viên. `[ASSUMPTION]`

#### NFR riêng của MCP
- Công cụ đọc trả kết quả trong ≤ 3 giây ở 90% trường hợp với một năm dữ liệu của Hộ gia đình, không tính lần khởi động lạnh. `[ASSUMPTION]`
- Log, analytics, `audit_log` của MCP không chứa số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ (NFR chung).
- Giới hạn tần suất mỗi kết nối (mặc định 60 lần gọi mỗi phút), chỉnh từ xa được (FR-36). `[ASSUMPTION]`

### 4.17 Đám tiệc

**Mô tả:** Gia đình ghi lại từng Đám tiệc mình tổ chức (cưới, đám hỏi, sinh nhật, đầy tháng/thôi nôi, tân gia, tang lễ…): Ngân sách dự kiến, các khoản Chi, địa điểm và dịch vụ nhận tiệc, danh sách Khách mời và Tiền mừng; sau đám xem lại thu chi bằng biểu đồ và thấy **Tổng = Thu − Chi** của đám (con số có dấu, không gọi là lời hay lỗ — Vuong xác nhận 08/12). Khoản Chi và khoản Thu tiền mừng của Đám tiệc là Giao dịch thật trong sổ, tính vào Tài khoản tiền hay Quỹ mà tiền thật sự vào/ra, nên Số dư, Sổ và Báo cáo luôn đúng; trong Sổ và Báo cáo chúng gọn như Giao dịch thường, chi tiết của Đám tiệc chỉ xem ở màn Đám tiệc (Vuong xác nhận 08/12); danh sách Khách mời là dữ liệu riêng của Đám tiệc, không phải Giao dịch. Nhập được Khách mời và Chi phí từ file Excel theo mẫu tải trong app. Yêu cầu của chủ sản phẩm, 08/12/2026 ([sprint-change-proposal-2026-12-08-party-book.md](../../sprint-change-proposal-2026-12-08-party-book.md)). **Money Manager không có tính năng này, nên quy tắc Money Manager không áp dụng** (§0). Realizes UJ-7.

#### FR-62: Đám tiệc
Chủ hộ và Người ghi tạo, sửa, xoá được Đám tiệc; mọi Thành viên xem được.
- Mỗi Đám tiệc có: loại, tên, ngày tổ chức (một ngày, hoặc từ ngày – đến ngày), địa điểm (nhà hàng, nhà riêng…), dịch vụ nhận tiệc và người liên hệ (ô ghi chú tự do), Ngân sách dự kiến (một số tiền theo Tiền chính), các khoản dự kiến (tuỳ chọn: tên, Danh mục, số tiền), trạng thái, ghi chú.
- Loại gợi ý sẵn: Cưới, Đám hỏi, Sinh nhật, Đầy tháng/Thôi nôi, Tân gia, Tang lễ, Khác; người dùng gõ được loại mới, loại đã dùng trong Hộ hiện lại làm gợi ý. `[ASSUMPTION]`
- Trạng thái: **Sắp tới** (ngày tổ chức chưa qua), **Đã qua** (ngày đã qua nhưng chưa chốt), **Đã xong** (người dùng bấm "Đánh dấu đã xong"; vẫn sửa được). `[ASSUMPTION]`
- Danh sách Đám tiệc (S48) sắp xếp sắp tới trước, rồi mới nhất trước; mỗi Đám tiệc hiện loại, tên, ngày, trạng thái, Thu, Chi và Tổng (Thu − Chi, có dấu, màu như ở FR-65).
- Xoá là xoá mềm, khôi phục được trong 30 ngày (như FR-14). Xoá Đám tiệc không xoá Giao dịch đã gắn: chúng ở lại sổ, nhãn Đám tiệc trên dòng ghi "(đã xoá)"; Khách mời ẩn theo Đám tiệc và trở lại khi khôi phục. `[ASSUMPTION]`
- Ghi được khi mất mạng như mọi Giao dịch (FR-20).
- Đám tiệc thuộc sổ chung của Hộ; chưa có Đám tiệc riêng tư trong P1. `[ASSUMPTION]`

#### FR-63: Chi phí và Thu của Đám tiệc
Một khoản Thu hoặc Chi được gắn với một Đám tiệc.
- Ở form Giao dịch (S11) có ô "Đám tiệc" (tuỳ chọn) cho Thu và Chi; Chuyển khoản nội bộ không gắn được Đám tiệc (phí chuyển khoản cũng không). `[ASSUMPTION]`
- Ghi khoản Chi từ màn Đám tiệc (S49) mở S11 với Đám tiệc đã chọn sẵn. Khoản dự kiến chưa trả được "Ghi vào sổ" thành khoản Chi đã điền sẵn tên, Danh mục, số tiền.
- Khoản Thu, Chi gắn Đám tiệc là Giao dịch Thu, Chi bình thường trên đúng Tài khoản tiền hay Quỹ mà tiền thật sự vào hoặc ra: tính vào Số dư của Tài khoản tiền/Quỹ đó, vào Sổ, mọi Báo cáo và Ngân sách theo Danh mục như mọi Giao dịch; nguồn tiền có thể là Tài khoản riêng (khi đó người khác không thấy khoản đó, FR-13). (Vuong xác nhận 08/12)
- Trong Sổ, chi tiết Giao dịch, bảng S14 và Báo cáo, dòng Giao dịch gắn Đám tiệc gọn như dòng thường: Danh mục và ghi chú (nói chi cho việc gì) như mọi Giao dịch, cộng **một nhãn tên Đám tiệc** cho biết đến từ hay chi cho Đám tiệc nào; không thêm gì khác. Chạm nhãn mở S49; mọi chi tiết (Khách mời, Ngân sách, phân bổ, biểu đồ) chỉ có ở S49. (Vuong xác nhận 08/12)
- Tìm kiếm và lọc (FR-25) có điều kiện "Đám tiệc" (một hay nhiều Đám tiệc). Báo cáo theo khoảng (FR-24) có bộ lọc Đám tiệc: **Tất cả**, **chỉ một Đám tiệc**, hoặc **Không tính Đám tiệc** (để chi tiêu thường ngày không bị một đám cưới làm lệch). `[ASSUMPTION]`
- File xuất Excel/CSV của sổ (FR-31) có thêm cột "Đám tiệc" (tên) ở cuối; file JSON có Đám tiệc, Khách mời và `event_id` trên Giao dịch.

#### FR-64: Khách mời và Tiền mừng
Chủ hộ và Người ghi ghi được danh sách Khách mời của một Đám tiệc; mọi Thành viên xem được.
- Mỗi Khách mời có: họ tên, quan hệ, Tiền mừng (số tiền theo Tiền chính, có thể 0), số người đi cùng (không tính chính người đó), có đến hay không (Có / Không / Chưa rõ), hình thức nhận (Tiền mặt / Chuyển khoản, tuỳ chọn), quà hiện vật (tuỳ chọn, xem dưới), ghi chú.
- **Mừng bằng hiện vật hoặc vàng** (Vuong, 08/12/2026: "Cho phép chỉ ghi chú hoặc tính chung vào tài khoản loại vàng"): ngoài Tiền mừng bằng tiền, mỗi Khách mời có thể có
  - **Quà hiện vật** — một dòng chữ (ví dụ "1 bộ chén", "2 chỉ vàng"), **chỉ là ghi chú**: không vào Thu, Tổng hay tổng Tiền mừng; hiện trên dòng Khách mời và trong file Excel (Epic 15);
  - **Vàng** — số lượng và Loại vàng (ví dụ 2 chỉ SJC miếng), khi Hộ đã có Tài khoản vàng (FR-66; Epic 16). Số vàng này vào sổ bằng khoản Thu gắn Đám tiệc trên Tài khoản vàng, nên tính vào Số dư vàng, vào Thu và Tổng của Đám tiệc theo giá quy đổi lúc ghi (FR-67). S49 đối chiếu vàng theo **số lượng** (theo danh sách Khách mời so với đã ghi vào Tài khoản vàng) và có "Ghi phần vàng chênh vào sổ".
- Quan hệ gợi ý sẵn: Họ hàng, Bạn chung, Bạn cô dâu, Bạn chú rể, Đồng nghiệp, Hàng xóm, Đối tác, Khác; người dùng gõ được quan hệ mới, quan hệ đã dùng trong Hộ hiện lại làm gợi ý. Gợi ý theo loại Đám tiệc (Bạn cô dâu/Bạn chú rể chỉ gợi ý ở Cưới, Đám hỏi). `[ASSUMPTION]`
- **Thêm nhanh** cho tối bóc phong bì: nhập họ tên, Tiền mừng, chọn quan hệ, "Lưu và thêm tiếp" không rời màn; họ tên gợi ý từ Khách mời các Đám tiệc trước.
- Danh sách Khách mời tìm được theo tên, quan hệ, ghi chú; sắp xếp theo tên, Tiền mừng, quan hệ, mới thêm; lọc theo quan hệ, có đến. Chạy mượt với 1.000 Khách mời mỗi Đám tiệc. `[ASSUMPTION]`
- **Tiền mừng vào sổ.** Mỗi Khách mời **không** là một Giao dịch. Tiền mừng vào sổ bằng một hoặc vài khoản Thu gắn Đám tiệc, mỗi khoản theo Tài khoản tiền nhận tiền (ví dụ phong bì tiền mặt → Tiền mặt, khách chuyển khoản → Techcombank), vào Danh mục Thu người dùng chọn; app nhớ Danh mục đã dùng cho Tiền mừng của Đám tiệc đó. Bộ Danh mục mặc định không đổi (theo Money Manager, FR-44); Chủ hộ tạo được Danh mục Thu "Tiền mừng" ngay từ picker khi Hộ chưa có. `[ASSUMPTION]` S49 so **tổng Tiền mừng theo danh sách Khách mời** với **Tiền mừng đã ghi sổ** (Thu gắn Đám tiệc); khi lệch, nút "Ghi phần chênh vào sổ" mở S11 điền sẵn số chênh (theo hình thức nhận nếu có). `[ASSUMPTION]`
- **Tra cứu Khách mời** qua mọi Đám tiệc của Hộ (ở S48): gõ tên để thấy người đó đã mừng bao nhiêu ở Đám tiệc nào, để đáp lễ.
- Không thu số điện thoại, địa chỉ hay ngày sinh của Khách mời trong P1. `[ASSUMPTION]`

#### FR-65: Tổng kết, biểu đồ và file Excel của Đám tiệc
Mọi Thành viên xem được tổng kết của một Đám tiệc; Chủ hộ và Người ghi nhập được, mọi Thành viên xuất được.
- **Tổng kết** (S49): **Thu** (tổng Thu gắn Đám tiệc), **Chi** (tổng Chi gắn Đám tiệc) và **Tổng = Thu − Chi** (theo quy tắc tổng của FR-24 và Tiền chính của FR-11), hiện có dấu: dương theo màu Thu, âm theo màu Chi (màu Thu/Chi người dùng chọn, FR-25), bằng 0 màu trung tính. App không gọi con số này là "lời" hay "lỗ" ở đâu cả (Vuong xác nhận 08/12). Kèm Ngân sách dự kiến, Còn lại so với Ngân sách (hoặc Vượt), Tiền mừng đã ghi sổ, Tiền mừng theo danh sách Khách mời, số Khách mời, số người dự (Khách mời có đến cộng người đi cùng). Mọi con số được tính, không lưu (như FR-7).
- **Biểu đồ** (nhãn chỉ dùng Thu, Chi, Tổng): Chi theo Danh mục; Ngân sách so với thực chi theo khoản dự kiến (khi có); Tiền mừng theo quan hệ (tổng và số Khách mời mỗi quan hệ). Mỗi biểu đồ có dòng tóm tắt bằng chữ (NFR-11).
- Tổng kết theo quyền xem (FR-13): người khác không thấy khoản Chi gắn Đám tiệc trả từ Tài khoản riêng của người khác; chú thích "Không gồm Tài khoản riêng của người khác" luôn hiện.
- **File Excel mẫu** tải trong app: sheet Hướng dẫn, sheet Khách mời (Họ tên, Quan hệ, Tiền mừng, Số người đi cùng, Có đến, Hình thức nhận, Quà hiện vật, Ghi chú; từ Epic 16 thêm Vàng (số lượng) và Loại vàng), sheet Chi phí (Ngày, Nội dung, Danh mục, Danh mục con, Số tiền, Tài khoản tiền, Ghi chú); ô Quan hệ, Có đến, Hình thức nhận, Danh mục, Tài khoản tiền có danh sách chọn lấy từ Hộ lúc tải; tên cột theo Ngôn ngữ giao diện (FR-43), có nhận diện phiên bản mẫu.
- **Nhập** file mẫu vào một Đám tiệc: xem trước số dòng hợp lệ, từng dòng lỗi kèm lý do, quan hệ mới sẽ thêm, Danh mục/Tài khoản tiền chưa khớp (chọn ánh xạ); không ghi gì tới khi xác nhận; nhập lại cùng file không tạo trùng; hoàn tác được cả một lần nhập — cùng cách làm của FR-57. Dòng Chi phí thành khoản Chi gắn Đám tiệc; cột Tài khoản tiền chỉ nhận Tài khoản tiền người nhập được dùng (FR-13). Cần mạng.
- **Xuất** một Đám tiệc ra Excel cùng bộ sheet và cột với file mẫu (nhập lại được), kèm sheet Tổng kết; theo quyền xem (FR-13).

#### NFR riêng của Đám tiệc
- S49 hiện tổng kết và biểu đồ trong ≤ 1 giây với 1.000 Khách mời và 200 khoản Chi trên máy Android tầm trung. `[ASSUMPTION]`
- Analytics, log, báo cáo lỗi, `audit_log` không chứa tên Đám tiệc, địa điểm, tên Khách mời, quan hệ hay Tiền mừng (như NFR chung về số tiền và tên).

### 4.18 Vàng và giá thị trường

**Mô tả:** Nhiều gia đình Việt giữ vàng (vàng miếng, nhẫn trơn) và nhận vàng mừng ở đám cưới. Hộ lập **Tài khoản vàng** giữ một số lượng vàng theo đơn vị quen dùng (chỉ, lượng/cây, gram), đặt **giá quy đổi** cho mỗi đơn vị ra Tiền chính, và luôn thấy số vàng đó đáng bao nhiêu tiền. Tài khoản vàng là một tài sản riêng, có dòng riêng trên màn Tài khoản tiền và tính vào tổng theo "Tính vào tổng". App lấy giá vàng và tỷ giá ngoại tệ từ nguồn công khai để **gợi ý** cập nhật; Chủ hộ áp dụng (hoặc bật tự áp dụng); Giao dịch cũ không bao giờ đổi. Yêu cầu của chủ sản phẩm, 08/12/2026 ([sprint-change-proposal-2026-12-08-gold-prices.md](../../sprint-change-proposal-2026-12-08-gold-prices.md)), nguyên văn: "cho phép người dùng lập tài khoản vàng và config giá trị quy đổi cho khoản vàng đó ra tiền, nó sẽ tính là khoản riêng và cho phép người dùng xem giá trị quy đổi của số vàng đó sang tiền. Cân nhắc cho đọc API từ nguồn khác để cập nhật lại giá vàng trong App cũng như giá quy đổi giữa các loại tiền tệ." **Money Manager không có Tài khoản vàng hay giá tự động, nên quy tắc Money Manager không áp dụng cho phần vàng** (§0); phần tỷ giá giữ FR-11.

#### FR-66: Tài khoản vàng
Chủ hộ tạo, sửa, ẩn, xoá và khôi phục được Tài khoản vàng như mọi Tài khoản tiền (FR-7); mọi Thành viên xem được.
- **Loại vàng (của Hộ):** khi tạo Tài khoản vàng, Chủ hộ chọn một Loại vàng của Hộ đã có hoặc tạo Loại vàng của Hộ mới ngay trong form (Loại vàng riêng chỉ dùng cho Tài khoản riêng bằng vàng, xem dưới): tên tự đặt (ví dụ "SJC miếng", "Nhẫn 9999", "Vàng 18K"), đơn vị (**chỉ**, **lượng (cây)** hoặc **gram**), giá quy đổi cho 1 đơn vị (FR-67), nguồn giá thị trường (chọn từ danh sách hoặc "Chỉ nhập tay", FR-68). Đơn vị không đổi được sau khi tạo Loại vàng. Loại vàng dùng chung được cho nhiều Tài khoản vàng (ví dụ "Vàng của mẹ", "Vàng cưới" cùng là "SJC miếng").
- **Số dư là số lượng vàng** ("12,5 chỉ"), tính từ Giao dịch như mọi Tài khoản tiền (FR-7), luôn hiện kèm **giá trị quy đổi** ("≈ 106.500.000 ₫", FR-67). Số lượng ban đầu nhập theo đơn vị của Loại vàng.
- **Giao dịch bằng vàng:** Thu vàng (ví dụ được mừng 2 chỉ), Chi vàng (ví dụ mừng người khác 1 chỉ), **mua vàng** là Chuyển khoản nội bộ từ một Tài khoản tiền sang Tài khoản vàng (số tiền trả, số lượng nhận, giá suy ra — cùng cách Chuyển khoản khác tiền tệ của FR-11), **bán vàng** là Chuyển khoản ngược lại; điều chỉnh số dư (FR-8) khi cân lại. Ô số lượng giữ phần lẻ theo đơn vị: chỉ 2 chữ số (1 ly = 0,01 chỉ), lượng 3, gram 2.
- **Tính là khoản riêng** (Vuong, 08/12/2026; cách hiểu Vuong xác nhận 08/12): mỗi Tài khoản vàng là một dòng tài sản riêng trên màn Tài khoản tiền, trong nhóm mặc định "Vàng"; "Tính vào tổng" (FR-7) áp như mọi Tài khoản tiền.
- **Quyền** (Vuong xác nhận 08/12, Q-GOLD-4): Tài khoản vàng thuộc sổ chung, Chủ hộ quản lý; **Loại vàng của Hộ** chỉ Chủ hộ tạo, sửa. Không bật được Chuyển khoản tính như Chi (FR-50) `[ASSUMPTION]`.
- **Tài khoản riêng bằng vàng** (Vuong xác nhận 08/12, Q-GOLD-4 — đổi so với đề xuất "chỉ sổ chung"): Chủ hộ và Người ghi tạo được Tài khoản riêng (FR-13) bằng vàng; Người xem và Người ghi tạm khoá không, như mọi Tài khoản riêng (FR-5). Số dư là số lượng vàng; Thu/Chi vàng, mua/bán vàng bằng Chuyển khoản khác tiền tệ, điều chỉnh số dư như Tài khoản vàng. Riêng tư theo đúng FR-13, không đổi gì: chỉ chủ Quỹ thấy tên, số lượng, giá trị quy đổi và Thu/Chi bên trong, Chủ hộ không có ngoại lệ; tổng tài sản, tài sản ròng, biểu đồ và mọi bề mặt của người khác không gồm nó.
  - **Tiền tệ của Quỹ:** một Loại vàng của Hộ (giá trị theo giá quy đổi hiện hành của Loại vàng đó, FR-67), hoặc một **Loại vàng riêng** người tạo Quỹ tự tạo ngay trong form (Vuong xác nhận 08/12: mọi Thành viên tạo được Loại vàng cho Tài khoản riêng của mình, không chỉ Chủ hộ).
  - **Loại vàng riêng:** cùng các trường với Loại vàng của Hộ (tên, đơn vị không đổi sau khi tạo, giá quy đổi, nguồn giá thị trường hoặc "Chỉ nhập tay"); chỉ người tạo thấy và sửa, Chủ hộ không có ngoại lệ; không có trong cài đặt Tiền tệ và vàng của Hộ, không dùng được cho Tài khoản vàng, Khách mời hay Thành viên khác. Giá do chính người đó nhập tay hoặc "Áp dụng" giá thị trường; không có Tự áp dụng `[ASSUMPTION]`. Không xoá được, như Loại vàng của Hộ; bị xoá cùng Tài khoản riêng khi người đó rời Hộ (FR-6) `[ASSUMPTION]`.
  - **Chuyển khoản:** nạp, mua vàng từ sổ chung vào Tài khoản riêng bằng vàng như mọi Chuyển khoản vào Tài khoản riêng (người khác chỉ thấy "Tài khoản riêng" và số tiền phía nguồn). Quỹ có Loại vàng riêng chỉ chuyển ra được tới Tài khoản riêng khác của chính mình; muốn đưa ra sổ chung thì bán vàng sang một Tài khoản riêng bằng tiền trước, để tên và mã Loại vàng riêng không ra sổ chung `[ASSUMPTION]`.
  - Chi tiết còn là giả định `[ASSUMPTION]`: Tài khoản riêng bằng vàng không làm Tài khoản nhận tiền mặc định được, nên Chuyển khoản người khác gửi vào "Tài khoản riêng của <tên>" luôn vào một Quỹ bằng tiền; không có Quỹ chung bằng vàng (vàng ở sổ chung là Tài khoản vàng).
- Không tính lãi/lỗ khi bán vàng, không theo dõi danh mục đầu tư (§8) `[ASSUMPTION]`.

#### FR-67: Giá quy đổi và giá trị của vàng
Mỗi Loại vàng có một **giá quy đổi hiện hành** (số Tiền chính cho 1 đơn vị) trong cài đặt Hộ, cạnh tỷ giá của Tiền tệ phụ (FR-11); Chủ hộ nhập tay hoặc áp giá thị trường (FR-68).
- **Giá trị quy đổi** của một Tài khoản vàng hay Tài khoản riêng bằng vàng = số lượng × giá quy đổi hiện hành (của Loại vàng của Hộ, hay của Loại vàng riêng), tính lúc xem, không lưu. Hiện ở màn Tài khoản tiền, chi tiết Tài khoản vàng (Tài khoản riêng bằng vàng: chi tiết Quỹ, chỉ chủ Quỹ thấy), tổng tài sản và tài sản ròng (FR-10). **Khác có chủ đích với FR-11**, nơi Số dư bằng Tiền tệ phụ quy đổi theo tỷ giá đã lưu của từng Giao dịch: vàng định giá theo giá hiện hành để người dùng thấy vàng đang đáng bao nhiêu.
- Ghi Thu/Chi/Chuyển khoản bằng vàng: giá quy đổi hiện hành được điền sẵn (ô "Giá quy đổi", thay cho "Tỷ giá"), người ghi sửa được cho riêng Giao dịch đó; Giao dịch giữ giá đã lưu. Báo cáo Thu/Chi, Ngân sách, tổng Đám tiệc quy đổi khoản vàng theo giá đã lưu đó (FR-11, FR-24). Đổi giá quy đổi không đổi Giao dịch cũ.
- Giá thị trường dùng để định giá vàng là giá **mua vào** của nơi bán, tức số tiền nhà mình nhận nếu bán (Vuong xác nhận 08/12, Q-GOLD-2).
- Biểu đồ tài sản ròng (FR-10) định giá vàng ở mọi điểm theo giá hiện hành hôm nay; không lưu lịch sử giá (Vuong xác nhận 08/12, Q-GOLD-3).
- Chi tiết Tài khoản vàng hiện số lượng quy ra các đơn vị khác (1 lượng = 10 chỉ = 37,5 g) và dòng giá: giá quy đổi, giờ đặt hoặc áp dụng, nguồn.

#### FR-68: Cập nhật giá vàng và tỷ giá tự động
Hệ thống lấy định kỳ giá vàng (theo loại: vàng miếng SJC, nhẫn 9999…) và tỷ giá của các tiền tệ app hỗ trợ từ nguồn công khai; giá lấy được là **gợi ý**, Chủ hộ quyết định áp dụng. App trên máy không tự gọi nguồn bên ngoài.
- **Nguồn** (Vuong xác nhận 08/12, Q-GOLD-1): tỷ giá từ bảng tỷ giá công khai của Vietcombank, ExchangeRate-API làm dự phòng; giá vàng từ bảng giá SJC và một nơi bán làm dự phòng. Mỗi nguồn chỉ bật sau khi đã kiểm điều khoản sử dụng hoặc xin được phép (§7); giá nhập tay luôn dùng được.
- Tần suất: mỗi giờ trong khoảng 07:00–22:00 giờ Việt Nam (Vuong xác nhận 08/12).
- **Gợi ý:** khi giá thị trường khác giá hiện hành của một Loại vàng hay một Tiền tệ phụ, app hiện "Giá mới: 1 chỉ SJC miếng = 8.520.000 ₫ · cập nhật lúc 09:15 08/12 · Nguồn: SJC" ở chi tiết Tài khoản vàng, ở cài đặt Tiền tệ và vàng, và (chỉ với Chủ hộ) một dải trên màn Tài khoản tiền. Chủ hộ chạm **"Áp dụng"** cho một giá, hoặc mở sheet **"Cập nhật giá"** để xem mọi giá hiện hành → giá mới và áp dụng các giá đã chọn một lần.
- **Tự áp dụng:** cài đặt của Hộ "Tự áp dụng giá thị trường" (Chủ hộ bật, mặc định tắt): giá mới tự thành giá hiện hành khi có, không cần chạm; Chủ hộ nhập tay một giá thì giá nhập tay dùng tới khi có giá thị trường mới hơn (Vuong xác nhận 08/12).
- Áp giá chỉ đổi giá điền sẵn cho Giao dịch mới và giá trị quy đổi của Tài khoản vàng; **Giao dịch cũ không đổi**.
- Thành viên khác Chủ hộ thấy giá thị trường và dùng được nó cho riêng một Giao dịch ("Dùng giá thị trường" ở ô Giá quy đổi/Tỷ giá của S11); không đổi được giá hiện hành của Hộ.
- **Mất mạng và giá cũ:** app dùng giá lấy được lần cuối và luôn ghi giờ cập nhật; giá cũ hơn 24 giờ ghi "Giá có thể đã cũ"; giá cũ hơn 72 giờ không tự áp dụng (Vuong xác nhận 08/12).
- **Nguồn lỗi:** giữ giá tốt gần nhất; giá bất thường (lệch quá 15% với vàng, 5% với tỷ giá so với lần trước) chỉ được nhận khi lần chạy sau cho cùng giá (Vuong xác nhận 08/12). Người dùng không nhận thông báo đẩy nào về giá.
- Loại vàng "Chỉ nhập tay" không có gợi ý. Hộ có Tiền chính khác VND chỉ có gợi ý giá vàng khi đã có VND là Tiền tệ phụ.
- Ghi nguồn và ghi công bên cạnh giá theo điều khoản của từng nguồn (§7).

#### NFR riêng của vàng và giá thị trường
- Giá thị trường mới tới app trong ≤ 2 giờ sau khi nguồn đổi, trong khung giờ cập nhật `[ASSUMPTION]`.
- Không dữ liệu người dùng nào gửi tới nguồn giá; Analytics, log, báo cáo lỗi không chứa số lượng vàng, giá trị quy đổi hay tên Loại vàng (như NFR chung về số tiền và tên).
- Test tự động của hàm lấy giá dùng dữ liệu mẫu và nguồn giả, không bao giờ gọi nguồn thật (AGENTS.md).

### 4.19 Ăn uống — kcal, thực đơn, đi chợ và giảm cân của cả nhà

**Mô tả:** Module **Ăn uống** (en: *Meals*) giúp cả nhà lên thực đơn, theo dõi kcal và protein, đi chợ theo thực đơn, và theo dõi kế hoạch giảm cân của từng người. Nó thay file Excel kế hoạch ăn uống gia đình chủ sản phẩm đang dùng, với cùng công thức (FR-73, FR-77), và nhập được chính file đó (FR-78). Yêu cầu của chủ sản phẩm, 13/12/2026 (sprint-change-proposal-2026-12-13-nutrition.md). Money Manager không có tính năng này, nên quy tắc Money Manager (§0) **không áp dụng**; đây là phần riêng của OurMoney. Dữ liệu Ăn uống **không phải dữ liệu sổ**: không phải Giao dịch, không vào Số dư, Sổ, Báo cáo hay Ngân sách.

**Quyết định của Vuong (13/12/2026):** (1) ba epic của module chạy ngay sau Epic 16, trước Story 9.5 và Epic 20; (2) thực đơn do AI gợi ý đi qua kết nối MCP và claude.ai (FR-58…FR-60), app không tự gọi mô hình AI, không có API key; (3) **cả Hộ thấy** thực đơn, kcal, mục tiêu và cân nặng của mọi người (như file Excel); quyền sửa theo Vai trò, riêng Người xem tự ghi được món và cân nặng của hồ sơ gắn với mình (Q-NUT-2); người rời Hộ hay xoá tài khoản thì hồ sơ của họ bị xoá hẳn (Q-NUT-6); dữ liệu sức khoẻ là dữ liệu cá nhân nhạy cảm nên có bước đồng ý riêng khi bật module và khi lập hồ sơ cho một người (§7, CR-12).

**Gia đình dùng lại Hộ:** người trong nhà vào bằng Lời mời link hoặc mã (FR-4), đăng nhập trên nhiều thiết bị, thấy thay đổi theo thời gian thực (FR-1, FR-20, NFR-2). "Sửa" = Chủ hộ và Người ghi; "chỉ xem" = Người xem và Người ghi tạm khoá (FR-5). Không có hệ thống mời hay phân quyền thứ hai.

#### FR-72: Bật Ăn uống cho Hộ và đồng ý
Chủ hộ bật hoặc tắt module Ăn uống cho cả Hộ ở **Cài đặt Ăn uống**; mặc định tắt.
- **Bật lần đầu:** màn đồng ý nói rõ: module lưu cân nặng, chiều cao, tuổi, giới tính, mức vận động và thực đơn của người trong nhà — dữ liệu sức khoẻ, thuộc dữ liệu cá nhân nhạy cảm; **mọi Thành viên của Hộ thấy** dữ liệu này; chỉ lập hồ sơ cho người đã đồng ý (trẻ em: cha mẹ hoặc người giám hộ đồng ý); tắt và xoá được bất cứ lúc nào. Chủ hộ chạm "Đồng ý và bật"; app lưu bằng chứng đồng ý (ai, lúc nào, phiên bản văn bản; CR-12). Bước này cần mạng. Câu chữ là `[ASSUMPTION]`, chờ xác nhận pháp lý.
- **Tắt:** mọi lối vào biến mất với mọi Thành viên; dữ liệu giữ nguyên; bật lại thì thấy lại (không hỏi đồng ý lại nếu phiên bản văn bản không đổi).
- **Lối vào:** mục "Ăn uống" trong hub Hộ và Cài đặt (tab Cài đặt), và thẻ "Hôm nay ăn gì" ở đầu hub khi Hộ có ít nhất một hồ sơ; không thêm ô riêng ở thanh dưới `[ASSUMPTION]`. Bên trong module có ba tab **Hôm nay · Đi chợ · Cá nhân**.
- **Quyền:** Chủ hộ và Người ghi tạo, sửa, xoá mọi dữ liệu Ăn uống của Hộ (hồ sơ, thực phẩm, thực đơn, cân nặng, dấu "Đã mua"); Người xem và Người ghi tạm khoá chỉ xem, trừ phần tự ghi dưới đây. Chỉ Chủ hộ bật, tắt module và cài đặt AI của module (FR-79).
- **Tự ghi cho mình** (Vuong chốt 13/12/2026, Q-NUT-2): Người xem và Người ghi tạm khoá (`[ASSUMPTION]`: Người ghi tạm khoá như Người xem) ghi được **chỉ trên hồ sơ gắn với chính mình** (`membership_id` của hồ sơ là của họ): đổi trạng thái (Đã ăn / Không ăn / chưa đánh dấu) và lượng các món của mình, thêm món phát sinh cho mình (xoá, khôi phục món phát sinh của mình `[ASSUMPTION]`), thêm, sửa, xoá lần cân của mình. Họ không sửa thực đơn kế hoạch (Thực phẩm của món, ngày, bữa, cách nấu, ghi chú), không sửa hồ sơ và mục tiêu, kể cả của mình `[ASSUMPTION]`, không sửa Thực phẩm, không đánh dấu "Đã mua" `[ASSUMPTION]`, không nhập file, không áp dụng đề xuất AI. Người xem không gắn hồ sơ nào chỉ xem.
- **Riêng tư:** mọi dữ liệu Ăn uống thuộc phần chung của Hộ; không có hồ sơ hay thực đơn riêng tư ở P1 (Vuong 13/12).
- **Offline:** xem, đánh dấu, sửa, thêm món, ghi cân nặng, đánh dấu "Đã mua" chạy khi mất mạng như ghi sổ (FR-20); bước đồng ý, nhập file, xoá hẳn và AI cần mạng.
- **Xoá dữ liệu:** xoá một hồ sơ là xoá mềm, khôi phục được trong 30 ngày; "Xoá hẳn hồ sơ" (Chủ hộ, hoặc chính người được gắn với hồ sơ) xoá luôn thực đơn và nhật ký cân của người đó, không khôi phục được. Rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản thì hồ sơ gắn với người đó cùng thực đơn và nhật ký cân bị xoá hẳn (Vuong chốt 13/12/2026, Q-NUT-6). Xoá Hộ xoá mọi dữ liệu Ăn uống (FR-31).

#### FR-73: Hồ sơ ăn uống và mục tiêu
Mỗi người theo dõi có một **Hồ sơ ăn uống**; Chủ hộ và Người ghi lập, sửa; mọi Thành viên xem. Người xem không sửa được hồ sơ và mục tiêu, kể cả của mình `[ASSUMPTION]` (FR-72).
- **Gắn với ai:** một Thành viên của Hộ, hoặc một người không dùng app (trẻ nhỏ, ông bà) chỉ có tên hiển thị. Mỗi Thành viên gắn tối đa một hồ sơ; một Hộ tối đa 10 hồ sơ `[ASSUMPTION]`.
- **Đồng ý khi lập:** ô xác nhận "<tên> đã đồng ý cho ghi dữ liệu này và cho cả Hộ xem" (với chính mình: "Tôi đồng ý…"); app lưu bằng chứng (CR-12); cần mạng. Thành viên được gắn hồ sơ do người khác lập thấy một lần thông báo "Hồ sơ ăn uống của bạn do <người lập> lập; cả Hộ thấy" kèm lối sửa hoặc xoá hẳn `[ASSUMPTION]`.
- **Trường nhập** (đúng các ô nhập tay của file Excel): giới tính (Nam/Nữ), tuổi, chiều cao (cm), cân nặng lúc bắt đầu (kg), mức vận động (Ít vận động 1,2 · Vận động nhẹ 1,375 · Vận động vừa 1,55 · Vận động nhiều 1,725 · Rất nhiều 1,9), ngày bắt đầu kế hoạch, cân nặng mục tiêu (kg), thời gian dự kiến (tuần), mức calo tối thiểu an toàn (mặc định Nữ 1.200, Nam 1.500 kcal/ngày; sửa được), dung sai cho phép vượt mục tiêu (%), protein mong muốn (g/kg), chất béo (% tổng calo).
- **App tính, không lưu, khớp file Excel:**
  - Mức tối thiểu = số đã sửa, hoặc 1.200 nếu Nữ, 1.500 nếu Nam.
  - BMR (Mifflin-St Jeor) = 10 × kg + 6,25 × cm − 5 × tuổi + 5 (Nam) hoặc − 161 (Nữ); TDEE = BMR × hệ số vận động; BMI = kg / m² (hiện kèm nhãn Thiếu cân < 18,5 · Bình thường < 23 · Thừa cân < 25 · Béo phì độ I < 30 · Béo phì độ II `[ASSUMPTION: theo ngưỡng châu Á như file Excel]`), BMI ở cân nặng mục tiêu.
  - Số kg cần giảm = cân bắt đầu − cân mục tiêu; tổng thâm hụt = max(0, số kg) × 7.700 kcal; số ngày = số tuần × 7; ngày dự kiến đạt = ngày bắt đầu + số ngày; thâm hụt/ngày = tổng / số ngày (0 nếu số ngày = 0); thâm hụt/tuần = × 7; tốc độ = số kg / số tuần.
  - Calo theo kế hoạch = TDEE − thâm hụt/ngày; **★ Mục tiêu mỗi ngày = max(calo theo kế hoạch, mức tối thiểu)**; mục tiêu tuần = ★ × 7.
  - Thâm hụt áp dụng/ngày = max(0, TDEE − ★); số tuần nếu ăn đúng mục tiêu = tổng thâm hụt / (thâm hụt áp dụng × 7), hoặc "Không giảm được" khi thâm hụt áp dụng = 0; số tuần tối thiểu khuyến nghị = làm tròn lên (số kg / min(1, cân bắt đầu × 1%)).
  - Protein (g) = g/kg × cân bắt đầu; chất béo (g) = ★ × % chất béo / 9; carb (g) = max(0, (★ − protein × 4 − chất béo × 9) / 4).
  - **Đánh giá kế hoạch**, theo thứ tự, câu đầu tiên đúng: "Cân nặng mục tiêu phải nhỏ hơn cân nặng hiện tại" · "Calo theo kế hoạch thấp hơn mức an toàn → đã áp dụng <mức tối thiểu>; thời gian thực tế ≈ <số tuần> tuần" · "Thâm hụt > 1.000 kcal/ngày – quá nhanh, dễ mất cơ" · "Giảm > 1% cân nặng/tuần – hơi nhanh, nên kéo dài lên ≥ <số tuần tối thiểu> tuần" · "Kế hoạch hợp lý và an toàn".
- Hồ sơ không có mục tiêu giảm (mục tiêu ≥ cân bắt đầu) vẫn dùng được: ★ = max(TDEE, mức tối thiểu), không có đường cân kế hoạch `[ASSUMPTION]`.
- Mọi màn có mục tiêu ghi "Công cụ ước tính, không thay thế tư vấn y tế".
- "Bắt đầu chặng mới từ lần cân gần nhất": đặt ngày bắt đầu và cân bắt đầu theo lần cân mới nhất, giữ các trường khác `[ASSUMPTION]`.

#### FR-74: Thực phẩm
Hộ có một danh sách **Thực phẩm** (thực phẩm và món ăn) dùng chung; Chủ hộ và Người ghi tạo, sửa, xoá; mọi Thành viên xem.
- Mỗi Thực phẩm: tên, tên hiển thị ngắn, đơn vị (gợi ý: g, bát, bịch, chai, chén, cuốn, cái, cây, củ, gói, hộp, lon, ly, lá, lát, miếng, muỗng, muỗng canh, muỗng cà phê, mẹt, phần, quả, suất, trái, tép, tô, viên, xiên, đĩa, ổ; gõ được đơn vị khác), gram mỗi đơn vị (đơn vị "g" thì là 1), kcal, protein, carb, chất béo trên 100 g, nhóm (gợi ý: Dầu mỡ - Gia vị - Ăn vặt, Món ăn Việt, Rau củ, Sữa - Đồ uống, Thịt - Cá - Trứng, Tinh bột, Trái cây, Đậu - Hạt; gõ được nhóm khác), khẩu phần gợi ý (g), ⭐ hay ăn, thứ tự trong danh sách, cách mua (**Tự nấu – cần mua** hoặc **Mua sẵn – ăn ngoài**), ghi chú.
- App tính kcal mỗi khẩu phần = kcal/100 g × khẩu phần / 100 (không lưu).
- Tìm theo tên, lọc theo nhóm; ⭐ hay ăn lên đầu bộ chọn món.
- Xoá mềm; món cũ dùng thực phẩm đã xoá vẫn hiện "(đã xoá)" và vẫn tính kcal; khôi phục trong 30 ngày.
- Hộ mới bật module có danh sách trống; nạp bằng nhập Excel (FR-78) hoặc tạo tay. Không có bộ thực phẩm mặc định ở P1 `[ASSUMPTION]`.

#### FR-75: Thực đơn và Hôm nay
**Thực đơn** là các món theo người, ngày và **bữa** (Bữa sáng · Bữa trưa · Bữa phụ · Bữa tối; thứ tự trong ngày theo file Excel: sáng, trưa, phụ, tối).
- Mỗi món: Thực phẩm, số lượng theo đơn vị của Thực phẩm (bước 0,5; đơn vị g thì số nguyên), cách nấu (ngắn, hiện cạnh tên món), ghi chú, trạng thái **Chưa đánh dấu · Đã ăn ✔ · Không ăn ✖**; món **phát sinh** (thêm ngoài kế hoạch, luôn là đã ăn).
- Lượng của món: gram = số lượng × gram mỗi đơn vị; kcal, protein, carb, chất béo = giá trị trên 100 g × gram / 100.
- **Kế hoạch** của một ngày = mọi món trừ món phát sinh; **thực tế** = mọi món trừ món Không ăn (đã ăn + chưa đánh dấu + phát sinh), như file Excel.
- **Hôm nay** (tab đầu): xem hôm nay, ngày mai hoặc ngày bất kỳ; **Cả nhà** (món giống nhau trong cùng bữa gộp một dòng, ghi tổng lượng cần nấu và phần từng người) hoặc **từng người**.
- Chạm một món: đánh dấu Đã ăn hoặc Không ăn (chạm lại để bỏ dấu), đổi lượng, đổi món, sửa cách nấu, ghi chú, xoá. Thêm món phát sinh vào hôm nay; thêm món vào thực đơn ngày bất kỳ cho một hoặc nhiều người cùng lúc; chép thực đơn một ngày (của một người hoặc cả nhà) sang ngày khác `[ASSUMPTION]`.
- Mỗi người, mỗi ngày: kcal và protein thực tế so với ★ mục tiêu ngày và protein mục tiêu; **trạng thái ngày** như file Excel: Chưa có dữ liệu (thực tế = 0) · Vượt TDEE (thực tế > TDEE) · Vượt mục tiêu (thực tế > ★ × (1 + dung sai)) · Quá ít (thực tế < mức tối thiểu) · Đạt mục tiêu; và tuần kế hoạch đang chứa ngày đó (tuần 1 bắt đầu từ ngày bắt đầu kế hoạch): tổng thực tế từ đầu tuần so với mục tiêu tuần.
- Ghi, sửa, đánh dấu chạy khi mất mạng; thay đổi hiện trên máy khác theo NFR-2.

#### FR-76: Đi chợ
Từ thực đơn, app lập danh sách đi chợ của cả nhà cho một khoảng bữa.
- **Khoảng:** "Tối nay + Sáng·Trưa·Phụ mai" (mặc định) · "Tối nay + Sáng mai" · "Cả ngày hôm nay" · "Cả ngày mai" · "Cuối tuần (T7 + CN)" · "Tuỳ chọn" từ bữa X ngày A tới bữa Y ngày B; ngày gốc mặc định hôm nay, đổi được (như file Excel).
- **Gộp:** mọi món chưa bị đánh dấu Không ăn trong khoảng, của mọi hồ sơ, gộp theo Thực phẩm; cộng số lượng; hiện theo đơn vị của Thực phẩm, kèm quy ra gram khi đơn vị khác g; dưới dòng ghi phần của từng người; nhóm theo nhóm Thực phẩm. Thực phẩm "Mua sẵn – ăn ngoài" nằm ở mục riêng **Mua sẵn / ăn ngoài** cuối danh sách `[ASSUMPTION — Q-NUT-3]`. Cách xem thứ hai **Theo bữa**: mỗi bữa trong khoảng, lượng nấu cho cả nhà và phần từng người.
- **Đã mua:** Chủ hộ và Người ghi đánh dấu "Đã mua" từng dòng; dấu dùng chung cho cả Hộ theo khoảng bữa và hiện trên máy người khác trong ≤ 5 giây khi có mạng (NFR-2); "Bỏ hết dấu đã mua" cho khoảng đang xem; đổi lượng trong thực đơn thì dòng giữ dấu. Người xem và Người ghi tạm khoá thấy dấu, không đổi được `[ASSUMPTION]`.
- **Gửi qua Zalo:** "Gửi danh sách" tạo chữ thường (tiêu đề khoảng, từng nhóm, từng dòng có ô ☐/☑ và lượng) và mở bảng chia sẻ của hệ thống (Android), Web Share API hoặc chép vào bộ nhớ tạm kèm thông báo "Đã chép, dán vào Zalo" (web); không dùng SDK Zalo. Định dạng chữ `[ASSUMPTION]`.

#### FR-77: Cân nặng, thâm hụt và bảng 7 tuần
Tab **Cá nhân** cho mỗi hồ sơ: mục tiêu (FR-73), cân nặng, thâm hụt calo và bảng theo tuần.
- **Nhật ký cân:** ngày, cân nặng (kg, một số lẻ), ghi chú; mỗi lần cân hiện cân kế hoạch của ngày đó và chênh lệch ("đúng hoặc đi trước kế hoạch" khi chênh ≤ 0,2 kg, ngược lại "chậm hơn kế hoạch" `[ASSUMPTION]`). Chủ hộ và Người ghi thêm, sửa, xoá mọi lần cân; Người xem và Người ghi tạm khoá thêm, sửa, xoá lần cân của hồ sơ gắn với chính mình (Vuong chốt 13/12/2026, Q-NUT-2).
- **Cân kế hoạch** ngày d = cân bắt đầu − min(max(0, d − ngày bắt đầu) × thâm hụt áp dụng/ngày, tổng thâm hụt) / 7.700 (đúng công thức nhật ký cân của file Excel).
- **Biểu đồ:** cân thực tế (điểm) so với đường cân kế hoạch và đường cân mục tiêu, từ ngày bắt đầu tới ngày dự kiến đạt (hoặc tới lần cân mới nhất nếu muộn hơn); có "Xem dạng bảng".
- **Thâm hụt:** mỗi ngày đã qua = TDEE − thực tế (chỉ ngày có dữ liệu); mỗi tuần và luỹ kế so với tổng thâm hụt cần; ước giảm (kg) = thâm hụt đạt / 7.700.
- **Bảng 7 tuần** (tuần kế hoạch, bắt đầu từ ngày bắt đầu kế hoạch; xem được 7 tuần kế tiếp): mỗi tuần một hàng gồm khoảng ngày, kcal kế hoạch, kcal thực tế, còn dư hoặc vượt so với mục tiêu tuần, số ngày vượt mục tiêu (theo dung sai), thâm hụt đạt / cần, ước giảm (kg), luỹ kế thâm hụt đạt / cần, cân kế hoạch cuối tuần, cân trung bình thực tế trong tuần, protein trung bình/ngày; hàng cuối **Cả kế hoạch** ("Đủ thâm hụt" hoặc "Thiếu <n> kcal thâm hụt"). Cột cụ thể `[ASSUMPTION]`; mục tiêu tuần dùng ★ × 7 `[ASSUMPTION — Q-NUT-1]`.

#### FR-78: Nhập file Excel Ăn uống
Chủ hộ và Người ghi nhập file Excel kế hoạch ăn uống của gia đình để dùng ngay dữ liệu đang có (Vuong 13/12). Cấu trúc file ở `docs/nutrition-excel-format.md`.
- App đọc file trên máy, không gửi file lên máy chủ; chỉ đọc các ô nhập tay: sheet Thực phẩm, sheet Thực đơn và sheet Hồ sơ (kể cả nhật ký cân) của từng người; mọi cột công thức được app tính lại.
- **Không cố định tên người:** app tìm sheet người theo mẫu tên sheet ("Thực đơn <tên>", "Hồ sơ <tên>") và hỏi mỗi người trong file ứng với hồ sơ nào: một hồ sơ có sẵn, một hồ sơ mới gắn với một Thành viên, hoặc một hồ sơ mới không gắn ai; hồ sơ mới cần bước đồng ý của FR-73.
- **Xem trước:** số Thực phẩm mới / đã có, số món theo người, số lần cân, các trường hồ sơ đọc được, từng dòng lỗi kèm lý do (món không có trong Thực phẩm, số lượng không đọc được, bữa lạ, ngày sai); không ghi gì tới khi xác nhận.
- **Nhập lại không trùng:** mỗi dòng có định danh suy ra từ nội dung; dòng đã có thì giữ bản trong app; xem trước báo số dòng sẽ bỏ qua. Thực phẩm đã có mà số liệu trong file khác thì người nhập chọn "Cập nhật theo file" hoặc "Giữ bản trong app" (mặc định giữ) `[ASSUMPTION — Q-NUT-4]`.
- **Hoàn tác một lần nhập:** xoá mềm mọi bản ghi lần nhập đó tạo ra (như FR-57); cập nhật đã ghi đè không hoàn tác `[ASSUMPTION]`.
- Cần mạng. Không có xuất Excel cho Ăn uống ở P1 `[ASSUMPTION]`; file JSON xuất đầy đủ (FR-31) có dữ liệu Ăn uống.

#### FR-79: Thực đơn từ AI qua MCP
Thành viên nhờ AI của mình (Claude trên claude.ai, qua kết nối MCP của FR-58) gợi ý thực đơn 1–7 ngày cho một người theo mục tiêu của người đó; app xem trước rồi áp dụng.
- App **không** gọi mô hình AI, không có API key (Vuong 13/12). AI dùng cùng kết nối, đồng ý và thu hồi của FR-58.
- Chủ hộ bật "Cho AI đọc và đề xuất thực đơn" trong Cài đặt Ăn uống (mặc định tắt), cần cả "Cho phép kết nối AI trong Hộ" (FR-58) `[ASSUMPTION — Q-NUT-5]`.
- AI đọc: danh sách Thực phẩm; hồ sơ và mục tiêu đã tính (FR-73) của mọi người; thực đơn trong một khoảng ≤ 31 ngày.
- AI đề xuất thực đơn cho **một** hồ sơ, 1–7 ngày, từ hôm nay tới 30 ngày sau; mỗi món là một Thực phẩm có sẵn, số lượng, bữa, ngày (cách nấu, ghi chú tuỳ chọn); chế độ **Thêm vào** thực đơn đang có hoặc **Thay** các món chưa đánh dấu của những bữa được đề xuất.
- Đề xuất chờ trong app như FR-60: thẻ trong danh sách đề xuất từ AI và dải trên tab Hôm nay; màn xem trước hiện từng ngày, từng bữa, kcal và protein của ngày so với mục tiêu (trạng thái ngày như FR-75), món sẽ bị thay; **Áp dụng** hoặc **Bỏ**. Chỉ Chủ hộ và Người ghi áp dụng; Người xem chỉ có công cụ đọc. Đề xuất hết hạn sau 7 ngày.
- Giới hạn tần suất, số đề xuất chờ và nhật ký như FR-60; nhật ký không có tên món, lượng, kcal hay cân nặng.

#### NFR riêng của Ăn uống
- Tab Hôm nay và Cá nhân hiện trong ≤ 1 giây với 4 hồ sơ, 2 năm thực đơn (khoảng 35.000 món) và 500 Thực phẩm trên máy Android tầm trung `[ASSUMPTION]`.
- Analytics, log, báo cáo lỗi, `audit_log` và thông báo không chứa tên Thực phẩm hay món, số lượng, kcal, protein, cân nặng, chiều cao, tuổi, giới tính, ghi chú hay tên hồ sơ (mở rộng NFR-8, AGENTS.md).
- Mọi công thức của FR-73, FR-75, FR-77 có unit test khớp kết quả file Excel trên cùng dữ liệu, sai khác không quá đơn vị hiển thị (kcal và gram số nguyên, kg hai số lẻ).
- Test tự động chỉ dùng file Excel giả (tên "Người A", "Người B", số liệu bịa); file thật của gia đình không bao giờ vào repo, log hay CI.

## 5. Mô hình kiếm tiền

Mọi khác biệt Gói trong bảng (giới hạn, quảng cáo, Lượt AI) chỉ áp dụng từ P3 (§9).

|  | Miễn phí | Premium (áp cho một Hộ) | AI Ultra Plus (áp cho một Hộ) |
| --- | --- | --- | --- |
| Sổ chung, đồng bộ tức thì, offline, bản web | Có | Có | Có |
| Thành viên được ghi (Chủ hộ + Người ghi) | **Tối đa 2** | Không giới hạn | Không giới hạn |
| Người xem | **Tối đa 1** | Không giới hạn | Không giới hạn |
| Tổng số Thành viên | **Tối đa 3** | Không giới hạn | Không giới hạn |
| Số Quỹ chung (Tài khoản tiền loại Quỹ chung, FR-13; các loại Tài khoản tiền khác không giới hạn) | **Giới hạn** (Q3) | Không giới hạn | Không giới hạn |
| Tài khoản riêng | Không giới hạn `[ASSUMPTION]` | Không giới hạn | Không giới hạn |
| Quảng cáo trên app mobile (FR-35) | Có, vừa phải: thẻ native ở Sổ, banner ở màn xem, đôi khi video sau khi lưu | Không | Không |
| **Lượt AI mỗi ngày (FR-40)** | **5** | 50 | Không giới hạn (có ngưỡng sử dụng hợp lý) |
| Ngân sách cơ bản (FR-26) | Có | Có | Có |
| Dung lượng ảnh hoá đơn | **Giới hạn** (Q3) | Lớn hơn `[ASSUMPTION]` | Như Premium `[ASSUMPTION]` |
| Xu hướng nhiều khoảng (FR-24), xuất Excel (FR-31) | Có | Có | Có |
| Báo cáo nâng cao: so sánh Kỳ theo Danh mục, xuất PDF; Ngân sách nâng cao (FR-27) | Không `[ASSUMPTION]` | Có `[ASSUMPTION]` | Có `[ASSUMPTION]` |
| Đa tiền tệ (FR-11) | Có | Có | Có |
| Chủ đề màu (FR-25) | Mọi chủ đề (trước mắt, từ 31/12/2026) | Mọi chủ đề | Mọi chủ đề |

- **Đồng bộ luôn miễn phí** (nguyên tắc 4, §1.1).
- **Gói trả phí đi theo người mua** (quyết định của chủ sản phẩm): một Thành viên mua và áp cho một Hộ mình chọn; cả Hộ dùng chung quyền lợi (quy tắc ở FR-33, FR-34).
- **AI Ultra Plus** (quyết định của chủ sản phẩm): Gói cao nhất, dùng Trợ lý AI không giới hạn, giá cao hơn Premium vì mỗi Lượt AI tốn chi phí thật. Gồm mọi quyền lợi của Premium. `[ASSUMPTION]` Giá phải đủ bù chi phí AI của Hộ dùng nhiều nhất trong ngưỡng sử dụng hợp lý (SM-C4).
- **Giá trị cốt lõi của Premium** (quyết định của chủ sản phẩm): **bỏ quảng cáo** và **mở rộng Hộ**. Vợ chồng dùng miễn phí trọn vẹn, một người con vào xem miễn phí; nhu cầu trả tiền xuất hiện khi người thứ 3 cần ghi, khi có người thứ 4 (con thứ hai, ông bà, người giúp việc), hoặc khi muốn bỏ quảng cáo.
- `[NOTE FOR PM]` 5 Lượt AI/ngày ở Gói Miễn phí được bù bằng quảng cáo không cá nhân hoá, không có trên web; cả chi phí mỗi Lượt AI lẫn doanh thu quảng cáo mỗi Hộ đều chưa có số (SM-C4). Hạn mức 5/50 là tạm thời, chỉnh qua FR-36. Ước tính chi phí mỗi Lượt AI là điều kiện trước khi chốt giá (Q2).
- Bán theo tháng và theo năm; không bán gói trọn đời vì chi phí vận hành là chi phí định kỳ.
- Khoảng giá tham chiếu thị trường VN: 39–59 nghìn đồng/tháng, 149–449 nghìn đồng/năm (xem [research-landscape.md](research-landscape.md)). Giá chưa chốt (Q2).
- Ngân sách cơ bản (theo Danh mục), xu hướng nhiều khoảng, xuất Excel và đa tiền tệ là Miễn phí như ở Money Manager (quyết định của chủ sản phẩm, 25/11/2026); xếp Ngân sách cơ bản vào Miễn phí cũng sửa mâu thuẫn trong tài liệu kỹ thuật. Chỉ Ngân sách nâng cao thuộc Gói trả phí (Q4).

## 6. Yêu cầu phi chức năng xuyên suốt

- **NFR-1 Offline:** mọi thao tác xem, tạo, sửa Giao dịch dùng được khi mất mạng; không mất dữ liệu đã ghi khi app bị tắt trước lúc đồng bộ.
- **NFR-2 Đồng bộ:** khi các thiết bị đều có mạng, thay đổi hiện trên thiết bị khác trong ≤ 5 giây ở 95% trường hợp. Dữ liệu đặt ở `asia-southeast1` (Q13). `[ASSUMPTION: tài liệu gốc ghi "vài giây"]`
- **NFR-3 Nền tảng:** Android, iOS, web (PWA) từ cùng một bộ mã; app iOS từ P3, trước đó người dùng iPhone dùng bản web (FR-21). Tính năng giống nhau, trừ: widget, thông báo ghi nhanh và ô Cài đặt nhanh (chỉ app Android ở P1; iOS từ P3), lối tắt trên biểu tượng app (app Android; bản web đã cài chỉ trên Android Chrome, không có trên Safari iPhone), quảng cáo (bản web chỉ có banner, FR-35), Sign in with Apple (chỉ app iOS), và các giới hạn của bản web ở FR-21 (kể cả nhắc ghi sổ chỉ ở mức cố gắng trên web, FR-56).
- **NFR-4 Chi phí:** chi phí hạ tầng 0 USD ở giai đoạn gia đình; gần 0 USD tới khoảng 1.000 người dùng hoạt động/ngày; có cảnh báo khi chi phí vượt ngân sách đặt trước. Chi phí AI được đo riêng theo Hộ và theo Gói; có cảnh báo và có thể tạm tắt Trợ lý AI từ xa khi chi phí vượt ngân sách.
- **NFR-5 Mở rộng:** phục vụ tới 10.000 Hộ hoạt động, mỗi Hộ tới 10 Thành viên và 5.000 Giao dịch/năm, mà không phải thay kiến trúc. `[ASSUMPTION: con số]`
- **NFR-6 Bảo mật:** dữ liệu mã hoá khi truyền và khi lưu; mỗi Hộ chỉ đọc được dữ liệu của mình (FR-5); không bao giờ lưu mật khẩu ngân hàng.
- **NFR-7 Đổi được backend:** chủ sản phẩm có thể chuyển hạ tầng máy chủ mà Người dùng không phải đăng nhập lại, không mất dữ liệu, và có thể quay về hạ tầng cũ ngay khi lỗi. Cách làm ở [addendum.md](addendum.md).
- **NFR-8 Quan sát:** ghi nhận lỗi crash, số liệu sử dụng ẩn danh, cảnh báo chi phí. Số liệu sử dụng không chứa số tiền, ghi chú, tên Tài khoản tiền hay Danh mục.
- **NFR-9 Sao lưu:** dữ liệu được sao lưu định kỳ ở máy chủ, Người dùng không phải tự sao lưu; mất dữ liệu tối đa 24 giờ khi khôi phục từ sao lưu. `[ASSUMPTION: RPO]`
- **NFR-10 Độ ổn định:** tỷ lệ phiên không crash ≥ 99,5%. `[ASSUMPTION]`
- **NFR-11 Khả năng tiếp cận:** hỗ trợ cỡ chữ hệ thống và trình đọc màn hình ở các luồng ghi Giao dịch và xem báo cáo; cỡ chữ hệ thống tới 200% không làm vỡ luồng ghi Giao dịch. `[ASSUMPTION]` App có cài đặt "Cỡ chữ" riêng (50–200%, mặc định theo cỡ chữ hệ thống, cả trên bản web; chủ sản phẩm quyết 25/11/2026, mở xuống 50% ngày 31/12/2026).
- **NFR-12 Thời gian:** ngày giờ lưu theo chuẩn quốc tế (UTC), hiển thị theo múi giờ thiết bị. Các mốc theo ngày của hệ thống (đặt lại Lượt AI FR-40, huỷ Giao dịch đề xuất FR-39) dùng giờ Việt Nam.

## 7. Quyền riêng tư và pháp lý

**Căn cứ:** Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 (hiệu lực 01/01/2026) và Nghị định 356/2025/NĐ-CP (thay Nghị định 13/2023). Nghị định 356 xếp **thông tin tài khoản ngân hàng và lịch sử giao dịch vào dữ liệu cá nhân nhạy cảm**, nên OurMoney xử lý dữ liệu nhạy cảm. Dữ liệu lưu trên hạ tầng đám mây đặt ngoài Việt Nam được tính là **chuyển dữ liệu ra nước ngoài**.

| Mã | Yêu cầu | Hạn |
| --- | --- | --- |
| CR-1 | Màn hình đồng ý xử lý dữ liệu khi đăng ký, nêu rõ dữ liệu nhạy cảm và mục đích; rút lại được (rút lại được xử lý như yêu cầu xoá tài khoản, FR-31); lưu bằng chứng đồng ý (ai, lúc nào, phiên bản điều khoản). | P1 |
| CR-2 | Chính sách bảo mật công khai trên website (FR-48; cũng bắt buộc với Google Play, App Store, AdMob). Màn hình đồng ý và chính sách có bản tiếng Việt và tiếng Anh; khi hai bản khác nhau, bản tiếng Việt có giá trị. `[ASSUMPTION]` | Bản tối thiểu tiếng Việt: P1, trước lần đầu lên Google Play. Bản đầy đủ song ngữ trên website: P2 |
| CR-3 | Xuất dữ liệu mà Người dùng được xem, gồm toàn bộ dữ liệu của chính họ kể cả Tài khoản riêng (FR-31); xoá toàn bộ dữ liệu của Người dùng hoặc cả Hộ (FR-31). | P1 |
| CR-4 | Quảng cáo không cá nhân hoá; OurMoney không tự gửi dữ liệu chi tiêu cho mạng quảng cáo (FR-35). Bản web (sửa 29/12/2026): mã AdSense có khả năng đọc dữ liệu trong trang; màn đồng ý và chính sách bảo mật nói rõ, và Người dùng đồng ý lại (điều khoản phiên bản 2) trước khi mã được tải `[ASSUMPTION: gộp vào đồng ý cốt lõi có hợp lệ hay không, cần xác nhận pháp lý trước khi bật trên prod]`. | P3 |
| CR-5 | Nhật ký thao tác quản trị (thao tác của Chủ sản phẩm và đội vận hành trên dữ liệu người dùng) `[ASSUMPTION: phạm vi]`; quy trình xử lý và thông báo khi lộ lọt dữ liệu. | P2 |
| CR-6 | Hồ sơ đánh giá tác động xử lý dữ liệu (DPIA) và hồ sơ đánh giá chuyển dữ liệu ra nước ngoài, gửi cơ quan có thẩm quyền; hồ sơ nêu vùng đặt dữ liệu (Q13). | Trước beta công khai (P2) `[ASSUMPTION]` |
| CR-7 | Chỉ định người phụ trách bảo vệ dữ liệu cá nhân. | Trước beta công khai (P2) `[ASSUMPTION]` |
| CR-8 | Dữ liệu của Thành viên trẻ em (FR-47): Lời mời cho Thành viên trẻ em cần đồng ý của cha mẹ/người giám hộ theo luật, có lưu bằng chứng; khi có quảng cáo, Thành viên trẻ em không thấy quảng cáo. `[ASSUMPTION: ngưỡng tuổi — Q12]` | Đồng ý: trước beta công khai (P2). Quảng cáo: P3, cùng FR-35 |
| CR-9 | Trợ lý AI: (1) Đồng ý riêng trước khi gửi dữ liệu tới nhà cung cấp AI (FR-42). (2) Chỉ gửi tối thiểu cần thiết: câu nhắn/ảnh, tên Danh mục, tên Tài khoản tiền người nhắn được xem (Quỹ chung và Tài khoản riêng của chính người nhắn, không gồm Tài khoản riêng của người khác), Mẫu giao dịch người nhắn được xem, ánh xạ học từ thói quen (FR-41), giờ hiện tại. Không gửi lịch sử Giao dịch đầy đủ, Số dư hay tên Thành viên. (3) Hợp đồng với nhà cung cấp cấm dùng dữ liệu để huấn luyện và cấm lưu quá thời gian xử lý. (4) Nhà cung cấp AI được đưa vào hồ sơ chuyển dữ liệu ra nước ngoài (CR-6). (5) Lịch sử trò chuyện tự xoá sau 30 ngày. `[ASSUMPTION: thời hạn 30 ngày]` | P3 |
| CR-10 | Yêu cầu xoá tài khoản của Google Play (FR-31): xoá được trong app và qua link web không cần cài app; link khai báo ở mục An toàn dữ liệu; xoá thật dữ liệu, không chỉ vô hiệu hoá; dữ liệu giữ lại và thời hạn nêu trong chính sách bảo mật. App Store có yêu cầu tương tự khi lên iOS. | Trước lần đầu phát hành qua Google Play, kể cả kênh thử nghiệm (P1); App Store: P3 |
| CR-11 | Thống kê sử dụng cho trang quản trị (FR-71): app ghi ngày dùng và nền tảng của Người dùng (không số tiền, không nội dung sổ); chính sách bảo mật (CR-2) nêu dữ liệu này, mục đích (vận hành, chống gian lận), thời hạn giữ và việc người vận hành không xem được dữ liệu sổ. Dữ liệu: ngày mở app, ngày có ghi sổ (không nội dung), nền tảng. Cơ sở xử lý: xử lý cốt lõi, không cần đồng ý riêng (Vuong chốt 11/12/2026, Q-ADM-1); mục đích (chỉ ba mục đích này): vận hành và tối ưu hạ tầng kỹ thuật theo mức sử dụng thực tế; thống kê tổng hợp để cải thiện dịch vụ; phát hiện và ngăn chặn gian lận, lạm dụng; không dùng cho mục đích khác. Câu chữ bắt buộc trong chính sách bảo mật: xem dưới bảng. Thêm 11/12/2026. | P3, trước khi bật thống kê |
| CR-12 | Dữ liệu sức khoẻ của module Ăn uống (§4.19): đồng ý riêng của Chủ hộ khi bật module và xác nhận đồng ý của người được lập hồ sơ (cha mẹ, người giám hộ với trẻ em), lưu bằng chứng (ai, lúc nào, phiên bản văn bản, hồ sơ nào); xoá hẳn được từng hồ sơ; không đưa vào Analytics, log, báo cáo lỗi; đoạn riêng trong chính sách bảo mật. `[ASSUMPTION: câu chữ, cần xác nhận pháp lý]` | Đồng ý và bằng chứng: P1, cùng Epic 21. Xác nhận pháp lý: trước beta công khai (P2) |

**CR-11 — câu chữ chính sách bảo mật (Vuong chốt 11/12/2026):**

> **Dữ liệu sử dụng ứng dụng.** Mỗi ngày bạn mở ứng dụng, chúng tôi ghi nhận ngày đó, việc bạn có ghi hoặc sửa giao dịch hay không (không ghi nội dung, số tiền hay ghi chú) và nền tảng bạn dùng (Android, web). Dữ liệu này được dùng để: (1) vận hành và tối ưu hạ tầng kỹ thuật theo mức độ sử dụng thực tế; (2) thống kê tổng hợp nhằm cải thiện dịch vụ; (3) phát hiện và ngăn chặn gian lận hoặc lạm dụng, chẳng hạn lạm dụng mã ưu đãi. Dữ liệu được lưu tối đa 13 tháng, chỉ người vận hành ứng dụng xem được, không chia sẻ cho bên thứ ba hay dùng cho quảng cáo, và bị xoá khi bạn xoá tài khoản.

Kết nối AI bên ngoài (FR-58): dữ liệu sổ trong phạm vi của Thành viên đi tới nhà cung cấp AI do chính người đó chọn và chịu điều khoản của nhà cung cấp đó. OurMoney yêu cầu đồng ý riêng trước khi tạo kết nối, chính sách bảo mật (CR-2) có đoạn riêng về MCP, và Thành viên thu hồi kết nối bất cứ lúc nào.

Đám tiệc (§4.17): danh sách Khách mời là dữ liệu cá nhân của **người ngoài Hộ** (họ tên, quan hệ, Tiền mừng) do Hộ tự nhập cho việc riêng của gia đình. OurMoney chỉ lưu những trường ở FR-64 (không số điện thoại, địa chỉ, ngày sinh), không dùng chúng vào việc gì khác, không đưa vào Analytics, log hay báo cáo lỗi; chúng có trong file xuất (CR-3) và bị xoá cùng Đám tiệc (sau 30 ngày trong Thùng rác) hoặc cùng Hộ (FR-31). Chính sách bảo mật (CR-2) thêm một đoạn về dữ liệu Khách mời. `[ASSUMPTION: việc hộ gia đình tự ghi danh sách khách cho mục đích cá nhân không phát sinh nghĩa vụ xin đồng ý của từng Khách mời — cần người có chuyên môn pháp lý xác nhận cùng CR-6…CR-9]`

Giá thị trường (FR-68): hàm trên máy chủ đọc bảng giá công khai của nơi bán vàng và ngân hàng; không gửi dữ liệu người dùng nào tới nguồn giá. Nhiều nguồn (trang SJC, PNJ, DOJI, Bảo Tín Minh Châu, Vietcombank) không công bố API hay điều khoản cho phép dùng lại dữ liệu; trước khi bật trên `prod`, chủ sản phẩm kiểm điều khoản của từng nguồn đã chọn và xin phép bằng văn bản khi điều khoản không rõ; nguồn có điều khoản ghi công (ví dụ ExchangeRate-API) được ghi công cạnh giá. Giá chỉ để tham khảo, app ghi rõ "Giá tham khảo, không phải giá giao dịch". Nguồn đã chọn (Vuong xác nhận 08/12, Q-GOLD-1): tỷ giá Vietcombank, ExchangeRate-API dự phòng; giá vàng SJC và một nơi bán dự phòng; nguồn chưa kiểm xong điều khoản hay chưa có phép thì không bật trên `prod`; giá nhập tay luôn dùng được.

Ăn uống (§4.19): cân nặng, chiều cao, tuổi, giới tính, mức vận động và thực đơn là **dữ liệu sức khoẻ**, thuộc dữ liệu cá nhân nhạy cảm theo Luật 91/2025/QH15 và Nghị định 356/2025/NĐ-CP (trước đây Nghị định 13/2023). Theo quyết định của chủ sản phẩm (13/12/2026) cả Hộ thấy dữ liệu này, nên OurMoney: (1) chỉ bật module sau khi Chủ hộ đồng ý trên màn nêu rõ loại dữ liệu và việc cả Hộ thấy (FR-72); (2) chỉ lập hồ sơ cho một người sau xác nhận người đó đã đồng ý, hoặc cha mẹ, người giám hộ đã đồng ý với trẻ em (FR-73); (3) lưu bằng chứng của cả hai bước (CR-12); (4) không đưa dữ liệu này vào Analytics, log, báo cáo lỗi hay thông báo; (5) không gửi tới AI nào nếu Chủ hộ chưa bật riêng (FR-79), và khi gửi thì đi tới nhà cung cấp AI do chính Thành viên chọn, như FR-58; (6) xoá hẳn được từng hồ sơ, và xoá hẳn hồ sơ của người rời Hộ hoặc xoá tài khoản; (7) có trong file xuất (CR-3). Chính sách bảo mật (CR-2) thêm một đoạn về dữ liệu sức khoẻ. Câu chữ màn đồng ý và đoạn chính sách là `[ASSUMPTION]`; cần người có chuyên môn pháp lý xem trước khi mở cho người ngoài gia đình (beta công khai, P2).

`[NOTE FOR PM]` Cần người có chuyên môn pháp lý xác nhận CR-6…CR-9 (thời điểm bắt buộc, có được miễn trừ cho cá nhân/khởi nghiệp không, ngưỡng tuổi trẻ em — Q12, vùng đặt dữ liệu — Q13) trước khi mở beta công khai. Mức phạt có thể tới 5% doanh thu.

## 8. Ngoài mục tiêu (Non-Goals)

- Không phải app kế toán doanh nghiệp hay hộ kinh doanh.
- Không quản lý đầu tư, chứng khoán, tiền số. Tài khoản tiền loại đầu tư (FR-10) chỉ ghi số dư như Money Manager, không theo dõi giá hay danh mục đầu tư. Ngoại lệ có chủ đích (chủ sản phẩm, 08/12/2026): vàng (§4.18) có giá quy đổi và giá thị trường lấy tự động để biết giá trị; vẫn không tính lãi/lỗ, không biểu đồ giá, không cảnh báo giá.
- Không giữ tiền, không chuyển tiền thật, không kết nối thanh toán — OurMoney chỉ ghi sổ. Quỹ (FR-13) cũng chỉ là sổ ghi cho tiền đang nằm ở nơi khác (quỹ nhóm MoMo, tiền mặt để riêng…).
- Không đọc thông báo ngân hàng và không đồng bộ ngân hàng trong P1–P3 (để ở backlog, §9.4).
- Không mã hoá đầu cuối, không có bản desktop native.
- Ăn uống (§4.19) không phải app y tế: không chẩn đoán, không tư vấn dinh dưỡng chuyên môn, không đồng bộ thiết bị đeo hay Health Connect, không quét mã vạch hay ảnh món ăn, không có cơ sở dữ liệu thực phẩm tải sẵn ở P1; chỉ ước tính theo công thức của FR-73.
- Trợ lý AI không tự ghi vào sổ khi chưa có xác nhận, không tư vấn tài chính hay đầu tư, không trả lời ngoài chủ đề ghi Giao dịch (§4.13). AI bên ngoài nối qua MCP (§4.16) cũng không ghi được vào sổ khi chưa có xác nhận; OurMoney không kiểm soát câu trả lời của AI đó.
- Không lấy quảng cáo làm nguồn thu chính: không đánh đổi trải nghiệm ghi chép để tăng doanh thu quảng cáo (SM-C1).

## 9. Phạm vi và lộ trình phát hành

Lộ trình không gắn ngày: mỗi giai đoạn kết thúc khi đạt cổng của nó. Khi phải cắt phạm vi trong một giai đoạn, dùng nguyên tắc ở §1.1.

### 9.1 P1 — Bản cho gia đình

- **Nền tảng:** Android + web (PWA). Một người lớn trong gia đình tác giả dùng iPhone và ghi sổ qua bản web trên trình duyệt điện thoại trong P1–P2, với mọi tính năng ngang bằng ở dưới trừ widget; nhắc ghi sổ chỉ ở mức cố gắng (FR-21, FR-56). App iOS từ P3 để hoãn phí Apple 99 USD/năm (quyết định của chủ sản phẩm).
- **Tính năng:** FR-1…FR-17, FR-19, FR-20, FR-21 (gồm ghi nhanh trên trình duyệt điện thoại), FR-22 (Android), FR-23…FR-26, FR-30, FR-31, FR-36, FR-43…FR-45 (khung đa ngôn ngữ đủ từ đầu; tiếng Việt hoàn chỉnh, tiếng Anh có thể chưa đủ) `[ASSUMPTION: khung đa ngôn ngữ từ P1]`, FR-50…FR-57, FR-58…FR-60 (kết nối AI qua MCP, Epic 14 cuối P1 sau Epic 13; giai đoạn 2 OAuth cắt được nếu cần — quyết định của chủ sản phẩm, 06/12/2026), FR-61 (thông báo chung từ OurMoney, Epic 12 — quyết định của chủ sản phẩm, 08/12/2026; phần flash sale dùng được từ P3 khi có Gói trả phí), FR-62…FR-65 (Đám tiệc, Epic 15 sau Epic 14 — Vuong xác nhận 08/12; yêu cầu của chủ sản phẩm 08/12/2026 `[ASSUMPTION: thuộc P1]`), FR-66…FR-68 (vàng và giá thị trường, Epic 16 sau Epic 15; yêu cầu của chủ sản phẩm 08/12/2026 `[ASSUMPTION: thuộc P1]`), FR-72…FR-79 (Ăn uống, Epic 21–23 ngay sau Epic 16, trước Story 9.5 và Epic 20 — Vuong quyết định 13/12/2026, để gia đình bỏ file Excel ăn uống ngay ở P1); CR-1, CR-2 (bản tối thiểu), CR-3, CR-10, CR-12 (đồng ý và bằng chứng). Chưa áp giới hạn Gói, chưa có quảng cáo. `[ASSUMPTION: không áp giới hạn Gói ở P1]` Ngoại lệ có chủ đích: chủ đề màu trả phí (FR-25) đã hiện khoá từ P1, chưa mở được cho đến P3 (quyết định của chủ sản phẩm, 05/12/2026).
- **Ngang bằng Money Manager:** P1 gồm mọi tính năng Money Manager mà gia đình tác giả đang dùng — thẻ tín dụng, thẻ ghi nợ, Trả góp, tiết kiệm/đầu tư/bảo hiểm/khoản vay/thấu chi/bất động sản và Chuyển khoản tính như Chi, nhóm và Tính vào tổng của Tài khoản tiền, phí chuyển khoản, số tiền âm, sao chép và sửa hàng loạt, các cách xem sổ, Ghi chú theo ngày, Carry-over, xu hướng nhiều khoảng, Ngân sách, ảnh hoá đơn, đa tiền tệ (kể cả Chuyển khoản khác tiền tệ), nhắc ghi sổ, nhập/xuất Excel, widget Android — vì SM-1 đòi cả nhà bỏ hẳn Money Manager (quyết định của chủ sản phẩm, 25/11/2026; đối chiếu ở [gap-money-manager.md](../../ux-designs/ux-our-money-management-2026-11-24/.working/gap-money-manager.md)). Một số tính năng nhỏ (màu Thu/Chi, màn mở đầu, độ trong suốt widget, đặt lại gợi ý ghi chú) cũng vào P1, theo quyết định riêng của chủ sản phẩm đưa nốt các tính năng Money Manager còn lại vào P1. Thứ tự làm bên trong P1 đã chốt theo năm tầng, không cắt phạm vi (Q14).
- **Phát hành một lần:** P1 phát hành cho gia đình một lần, khi đủ phạm vi ở trên — ngoại lệ có chủ đích với nguyên tắc 1 (§1.1); rủi ro ra chậm đã được chấp nhận (§11).
- **Quỹ:** Quỹ là Tài khoản tiền loại Quỹ ngay từ P1 (FR-13); mô hình Quỹ cũ (nhãn gắn trên Giao dịch) không còn dùng.
- **Điều kiện đưa lên Google Play:** xoá tài khoản trong app và qua link web (FR-31, CR-10) phải chạy được trước lần phát hành đầu tiên qua Google Play, kể cả kênh thử nghiệm. P1 phát hành cho gia đình qua kênh thử nghiệm của Google Play (quyết định của chủ sản phẩm), và Google Play đòi link chính sách bảo mật ngay từ lúc đó, nên trang chính sách bảo mật tối thiểu (CR-2) phải có từ P1.
- **Cổng sang P2:** SM-1 đạt.

### 9.2 P2 — Beta công khai

- **Thêm:** FR-18, FR-28, FR-29, FR-32, FR-47, FR-48 (trang giới thiệu, chính sách), FR-49; tiếng Anh hoàn chỉnh cho mọi màn hình, và từ đây không phát hành màn hình chỉ có một ngôn ngữ (FR-43, §4.14); CR-2, CR-5…CR-7, CR-8 (đồng ý của cha mẹ cho Thành viên trẻ em). `[ASSUMPTION: tiếng Anh đủ từ P2 vì gia đình dùng tiếng Việt]`
- **Gói và quảng cáo:** chưa bán Gói trả phí và chưa có quảng cáo (quyết định của chủ sản phẩm). Chưa áp giới hạn Gói Miễn phí nào — Thành viên, Quỹ chung, dung lượng ảnh — để không làm hỏng trải nghiệm beta (Trợ lý AI chưa có nên chưa có giới hạn Lượt AI). `[ASSUMPTION]`
- **Cổng sang P3:** SM-2 và SM-3 đạt; không có lỗi mất dữ liệu nào chưa xử lý.

### 9.3 P3 — Ra mắt thương mại

- **Thêm:**
  - Nền tảng: app iOS (kèm Sign in with Apple ở FR-1, widget iOS và lối tắt trên biểu tượng app iOS ở FR-22).
  - Tính năng: FR-27, FR-33, FR-34, FR-35, FR-69, FR-70, FR-71 (thêm 11/12/2026), FR-48 (`app-ads.txt`); Trợ lý AI FR-37…FR-42 và FR-46.
  - Pháp lý: CR-4, CR-8 (không quảng cáo cho Thành viên trẻ em), CR-9, CR-11.
  - Gói: Gói AI Ultra Plus; bật bốn giới hạn Gói Miễn phí: Thành viên (2 Thành viên được ghi + 1 Người xem), số Quỹ chung, dung lượng ảnh, 5 Lượt AI/ngày. Quảng cáo ra cùng lúc với Gói trả phí và CR-8 (quyết định của chủ sản phẩm). `[ASSUMPTION: Trợ lý AI ra ở P3 vì hạn mức gắn với Gói trả phí]`
- **Thứ tự trong P3:** có thể phát hành theo hai đợt để đo riêng tác động lên SM-4 — đợt 1: app iOS, Premium, giới hạn Gói, quảng cáo, CR-4, CR-8; đợt 2: Trợ lý AI, AI Ultra Plus, CR-9. `[ASSUMPTION]`
- **Chuyển tiếp cho Hộ beta:** Hộ beta vượt giới hạn Gói Miễn phí (Thành viên, Quỹ chung, dung lượng ảnh) được xử lý theo Q5. Trong lúc chờ chốt, mặc định: Hộ beta được tặng Premium 3 tháng kể từ ngày bật giới hạn Gói; hết thời hạn thì áp FR-34 như mọi Hộ mất Gói trả phí. `[ASSUMPTION]`
- **Tiêu chí hoàn thành P3:** đo được SM-4 sau 90 ngày; SM-C1, SM-C2, SM-C4 nằm trong ngưỡng; không có lỗi mất dữ liệu hay lỗi quyền lợi Gói nào chưa xử lý. `[ASSUMPTION]`

### 9.4 Backlog — làm sau cùng

- **Đọc thông báo biến động số dư trên Android** (F10) để gợi ý Giao dịch, kèm hàng chờ xác nhận — quyết định của chủ sản phẩm: không còn là điểm khác biệt (Money Lover, MISA đã có), rủi ro chính sách Google Play và không làm được trên iOS. Khi làm: hàng chờ cho phép chọn Tài khoản tiền (kể cả Quỹ) và Danh mục ngay lúc xác nhận; mẫu nhận diện thông báo của từng ngân hàng chỉnh từ xa được (FR-36), không cần phát hành app.
- **Đồng bộ ngân hàng qua Casso/SePay** (F13), dự kiến thuộc Gói trả phí như tài liệu kỹ thuật vì có phí dịch vụ. `[ASSUMPTION: đi cùng F10 vì cùng nhóm nhập tự động]`
- **Sổ đi đám** (Q-EV-1): ghi Tiền mừng nhà mình đã mừng ở đám của người khác, để đáp lễ cho cân. Bản P1 chỉ có tra cứu Khách mời (FR-64); khoản Chi đi đám vẫn ghi như khoản Chi thường. (Vuong xác nhận 08/12: để backlog, không là story của Epic 15.)
- Nguyên tắc giữ lại cho backlog: mọi Giao dịch đến từ nguồn tự động phải vào hàng chờ để Người dùng xác nhận, không ghi thẳng vào sổ.

## 10. Chỉ số thành công

**Hộ hoạt động:** Hộ có ít nhất 1 Giao dịch mới trong 7 ngày gần nhất. Dùng cho SM-3, SM-4, SM-8, SM-C3. `[ASSUMPTION]`

**Chính**
- **SM-1 Gia đình chuyển hẳn:** cả hai người lớn trong nhà tác giả chỉ ghi trên OurMoney (app Android, hoặc bản web trên điện thoại với người dùng iPhone) trong 4 tuần liên tục, không mở Money Manager; số dư các Tài khoản tiền và dư nợ thẻ tín dụng khớp ngân hàng khi đối chiếu cuối Kỳ. Validates FR-9, FR-14, FR-20, FR-21, FR-30, FR-50, FR-53, FR-57 và các FR ngang bằng Money Manager ở §9.1. `[ASSUMPTION]`
- **SM-2 Giữ chân Hộ beta:** ≥ 30 Hộ beta; ≥ 40% Hộ beta còn ít nhất 1 Giao dịch/tuần ở tuần thứ 4. Validates FR-16, FR-20, FR-32. `[ASSUMPTION]`
- **SM-3 Sổ thật sự là sổ chung:** ≥ 60% Hộ hoạt động có ≥ 2 Thành viên cùng ghi Giao dịch trong một Kỳ. Validates FR-4, FR-5, FR-20 — đây là điểm khác biệt cốt lõi. `[ASSUMPTION]`
- **SM-4 Chuyển đổi trả phí:** 3–5% Hộ hoạt động được áp Gói trả phí trong 90 ngày sau P3. Validates FR-33. `[ASSUMPTION]`

**Phụ**
- **SM-5 Độ tin cậy đồng bộ:** 0 báo cáo mất Giao dịch đã ghi; tỷ lệ phiên không crash ≥ 99,5% (lấy từ NFR-10). Validates FR-15, FR-20, NFR-10.
- **SM-6 Tốc độ ghi:** trung vị thời gian từ mở form tới lưu Giao dịch ≤ 10 giây. Validates FR-16, FR-22. SM-6 cũng là chỉ số đối trọng cho độ phức tạp của form ghi ở P1 (phí, tỷ giá, Trả góp — nguyên tắc 5 "Đơn giản"). `[ASSUMPTION]`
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
| Đối thủ lớn (Money Lover, MISA) thêm sổ chung có phân quyền | Mất điểm khác biệt | P1 nay ra chậm hơn vì phát hành một lần khi đủ ngang bằng Money Manager (đã chấp nhận, §1.1), nên rủi ro này cao hơn trước; giữ P2 gọn để mở beta sớm sau SM-1; đo SM-3 để chứng minh giá trị sổ chung |
| Giới hạn Thành viên của Gói Miễn phí làm Hộ bỏ đi thay vì trả tiền | Không có doanh thu, mất người dùng | Theo dõi SM-C2; giới hạn chỉnh từ xa được |
| **Nền tảng và chuyển đổi** | | |
| Người lớn dùng iPhone phải ghi qua bản web ở P1–P2 (offline, khoá app, thông báo, nhắc ghi sổ kém hơn app; không có widget) | Bỏ dở, kẹt SM-1 | Tiêu chí ghi nhanh trên điện thoại ở FR-21; ghim bản web lên màn hình chính (cũng là điều kiện để nhận nhắc trên iPhone, FR-56); đưa app iOS lên sớm hơn nếu cổng P2 kẹt vì lý do này |
| Định dạng file xuất Money Manager khác dự kiến | Không chuyển được dữ liệu cũ, kẹt SM-1 | Lấy file mẫu thật từ máy đang dùng trước khi làm FR-30 (đã có 06/12/2026; FR-30 đã sửa theo file thật). File sao lưu `.mmbak` thật (10/12/2026) đã phân tích cấu trúc; nghĩa một số cột còn là giả định, Vuong kiểm trên máy (`docs/money-manager-backup-format.md`, mục Open questions) |
| Hành vi Money Manager PRD giả định nhưng chưa kiểm tra (các chỗ gắn `[ASSUMPTION: kiểm tra trên máy đang dùng MM]`: FR-7, FR-9, FR-10, FR-11, FR-17, FR-23, FR-25, FR-50, FR-54) | Làm sai so với thói quen của gia đình, kẹt SM-1 | Chủ sản phẩm kiểm tra trên máy đang dùng Money Manager: FR-9 (số phải trả khi có Trả góp) và FR-50 **trước bước kiến trúc** vì quyết định cách tính báo cáo; các chỗ còn lại trước khi làm FR đó |
| Phạm vi P1 lớn hơn nhiều sau khi thêm tính năng ngang bằng Money Manager | P1 ra chậm, trái nguyên tắc 1 (§1.1) | **Chấp nhận** (quyết định của chủ sản phẩm, 25/11/2026): P1 phát hành cho gia đình một lần khi đủ phạm vi, không chia bản. Giảm bằng: chủ sản phẩm tự dùng bản đang làm trên máy mình song song với Money Manager trước khi đưa cả nhà `[ASSUMPTION]`; danh sách ngang bằng ở §9.1 làm danh sách kiểm tra trước phát hành; thứ tự làm bên trong P1 theo năm tầng (Q14), mốc tự dùng ở cuối tầng 2; không cắt phạm vi kể cả khi kéo dài (chủ sản phẩm, 26/11/2026); cổng SM-1 giữ nguyên |
| Báo cáo khác nhau theo người xem vì Tài khoản riêng (FR-13) | Vợ chồng thấy hai con số tổng khác nhau, nghi sổ sai | Báo cáo ghi rõ con số không gồm Tài khoản riêng của người khác (FR-13); Chuyển khoản vào/ra Tài khoản riêng vẫn hiện với mọi người nên Số dư các Tài khoản tiền chung vẫn khớp |
| Chính sách Google Play/App Store (mua trong app, Sign in with Apple) | Chậm duyệt | Đọc chính sách trước khi làm FR-1 (iOS), FR-33 |
| Tài khoản Google Play cá nhân mới có thể phải qua thử nghiệm kín trước khi phát hành công khai | Chậm phát hành công khai | Rủ người thử từ sớm |
| **Kỹ thuật và chi phí** | | |
| Xung đột khi hai người sửa cùng Giao dịch offline | Mất chỉnh sửa | FR-15 Lịch sử sửa |
| Chi phí hạ tầng tăng theo lượt đọc | Hoá đơn tăng nhanh | NFR-4 cảnh báo chi phí; SM-C3 |
| Firestore là NoSQL nên báo cáo phức tạp (Kỳ tuỳ chỉnh tính lại, theo Người tạo, Dòng tách, xu hướng nhiều khoảng, Chuyển khoản tính như Chi, quy đổi tiền tệ theo từng Giao dịch, báo cáo theo người xem vì Tài khoản riêng, báo cáo nâng cao) khó làm và tốn lượt đọc | Báo cáo chậm, chi phí tăng | Tính trên máy, bảng tổng hợp, phân trang; khi lớn chuyển báo cáo sang kho phân tích hoặc đổi backend (NFR-7, [addendum.md](addendum.md) §4, §5) |
| Phụ thuộc một nhà cung cấp hạ tầng | Chuyển đi tốn công | NFR-7 |
| **Trợ lý AI** | | |
| Chi phí AI vượt doanh thu (nhất là AI Ultra Plus không giới hạn) | Lỗ trên mỗi Hộ dùng nhiều | Ngưỡng sử dụng hợp lý (FR-40), đo SM-C4, hạn mức chỉnh từ xa, tạm tắt AI từ xa (NFR-4) |
| Trợ lý AI hiểu sai số tiền hoặc Danh mục | Sổ sai, mất niềm tin | Bắt buộc xác nhận (FR-39), đánh dấu trường tự suy ra, đo SM-7 |
| Gửi dữ liệu tài chính nhạy cảm tới nhà cung cấp AI nước ngoài | Vi phạm pháp lý | CR-9, đồng ý riêng, gửi dữ liệu tối thiểu |
| **Pháp lý** | | |
| Pháp lý dữ liệu nhạy cảm và chuyển dữ liệu ra nước ngoài | Phạt tới 5% doanh thu, mất uy tín | §7, tư vấn pháp lý trước P2 |

## 12. Câu hỏi mở

- **Q1.** Tên app và tên miền? — Một phần đã chốt (27/11/2026): `applicationId` Android = `com.ourmoney.app` (không đổi được sau lần upload Google Play đầu tiên). Tên hiển thị và tên miền vẫn mở, chốt trước Epic 5 (trang xoá tài khoản, chính sách bảo mật).
- **Q2.** Giá Premium và AI Ultra Plus theo tháng và theo năm? Có dùng thử miễn phí không?
- **Q3.** Gói Miễn phí cho bao nhiêu Quỹ chung? Giới hạn dung lượng ảnh hoá đơn là bao nhiêu?
- **Q4.** Gói trả phí có bao gồm Báo cáo nâng cao và Ngân sách nâng cao (FR-27) như tài liệu gốc không? Premium gồm những gì ngoài bỏ quảng cáo, không giới hạn Thành viên, không giới hạn Quỹ chung và 50 Lượt AI/ngày? AI Ultra Plus có Báo cáo nâng cao không?
- **Q5.** Hộ beta đang vượt giới hạn Gói Miễn phí (Thành viên, Quỹ chung, dung lượng ảnh) khi ra P3: tặng Premium một thời gian, hay giữ quyền vĩnh viễn? (Mặc định tạm ở §9.3.)
- **Q6.** Phí RevenueCat cho tài khoản cá nhân hiện là bao nhiêu? (Casso/SePay hoãn theo backlog.)
- ~~**Q7.**~~ Đã giải ở bước kiến trúc (26/11/2026, AD-16): xoá tài khoản xoá dữ liệu đang dùng ngay; dữ liệu đã xoá rời khỏi bản sao lưu trong ≤ 14 ngày (sao lưu hằng ngày giữ 14 ngày, PITR 7 ngày). Còn mở cho chủ sản phẩm: giữ bằng chứng đồng ý bao lâu sau khi xoá tài khoản.
- **Q8.** Các câu hỏi mô hình dữ liệu cần chốt trước kiến trúc (Kỳ tuỳ chỉnh, Dòng tách, Giao dịch định kỳ, loại Tài khoản tiền mới kể cả Quỹ, Chuyển khoản khác tiền tệ, lưu ảnh, riêng tư Tài khoản riêng, Gói đi theo người mua) — xem [addendum.md](addendum.md) §5.
- **Q9.** Trợ lý AI có cần trả lời câu hỏi về chi tiêu ("tháng này ăn uống hết bao nhiêu?") không, và nếu có thì từ giai đoạn nào?
- **Q10.** Ngưỡng sử dụng hợp lý của AI Ultra Plus là bao nhiêu Lượt AI/ngày, và "tạm chậm lại" khi vượt ngưỡng là gì cụ thể?
- **Q11.** Ngôn ngữ thứ ba là gì và khi nào?
- **Q12.** Ngưỡng tuổi của Thành viên trẻ em theo luật (mặc định dưới 16, FR-47) và hình thức đồng ý của cha mẹ/người giám hộ nào đủ giá trị pháp lý? Cần chốt trước beta công khai (CR-8).
- ~~**Q13.**~~ Đã giải ở bước kiến trúc (26/11/2026, AD-16): Firestore, Functions và Storage đặt ở `asia-southeast1` (Singapore). Hồ sơ chuyển dữ liệu ra nước ngoài (CR-6) ghi vùng này.
- ~~**Q14.**~~ Đã giải (26/11/2026, quyết định của chủ sản phẩm): P1 làm theo năm tầng, tầng sau dựa trên tầng trước; epic và story theo đúng thứ tự này.
  1. **Nền móng:** khung app và đa ngôn ngữ (FR-43…FR-45), đăng nhập (FR-1), tạo Hộ (FR-3), mời, phân quyền và vòng đời Thành viên (FR-4…FR-6, làm sớm để Security Rules theo Vai trò đúng ngay từ đầu), ghi offline và đồng bộ (FR-20), bản web (FR-21), cấu hình từ xa (FR-36).
  2. **Sổ dùng được** (mốc chủ sản phẩm tự dùng song song với Money Manager): Tài khoản tiền và điều chỉnh số dư (FR-7, FR-8), Danh mục (FR-12), Quỹ chung (FR-13), ghi Giao dịch và lịch sử sửa (FR-14, FR-15), Nhập nhanh (FR-16), xem sổ (FR-25), Kỳ tuỳ chỉnh và báo cáo cơ bản (FR-23, FR-24).
  3. **Chặn SM-1:** Tài khoản riêng (FR-13), thẻ tín dụng (FR-9), Trả góp (FR-53), Chuyển khoản tính như Chi (FR-50), vay nợ và tài sản (FR-10), đa tiền tệ (FR-11), Giao dịch định kỳ (FR-17), Carry-over (FR-54), nhập từ Money Manager và từ Excel (FR-30, FR-57). Nhập từ Money Manager làm sau khi đã có mọi loại Tài khoản tiền để nhập một lần là đủ; lấy file xuất mẫu từ máy đang dùng Money Manager trước khi bắt đầu tầng này (§11).
  4. **Ngang bằng Money Manager:** Ngân sách (FR-26), sao chép và sửa hàng loạt (FR-51, FR-52), Ghi chú theo ngày (FR-55), nhắc ghi sổ (FR-56), ảnh hoá đơn (FR-19), widget Android (FR-22), khoá app (FR-2), xu hướng nhiều khoảng (FR-24).
  5. **Tinh chỉnh:** màu Thu/Chi, màn mở đầu Ngày/Lịch, độ trong suốt widget, đặt lại gợi ý ghi chú.

  **Cổng phát hành** (trước lần đầu đưa lên kênh thử nghiệm Google Play, §9.1): xuất dữ liệu và xoá tài khoản (FR-31, CR-10), chính sách bảo mật tối thiểu (CR-2), CR-1, CR-3.

  **Không cắt phạm vi:** P1 chỉ phát hành khi đủ cả năm tầng, kể cả tầng 5. Thứ tự này chỉ để sắp việc, không phải công cụ cắt phạm vi; nếu P1 kéo dài thì chấp nhận ra chậm (§1.1, §11).
- ~~**Q15.**~~ Đã giải (25/11/2026): Thành viên được ghi khác ghi được Chuyển khoản vào Tài khoản riêng của người khác, không ghi được Chuyển khoản ra hay Thu/Chi bên trong (FR-13).
- **Q-MCP-1.** Từ P3, kết nối AI qua MCP (§4.16) có gắn với Gói trả phí không (ví dụ chỉ Premium)? Bản P1 không giới hạn theo Gói.
- **Q-MCP-2.** Có cần công cụ MCP đọc Số dư/tổng theo Kỳ tính ở máy chủ không? Bản đầu không có (spine AD-11, AD-26).
- ~~**Q-EV-1.**~~ Đã giải (08/12/2026, Vuong xác nhận): Sổ đi đám (Tiền mừng nhà mình mừng người khác) để backlog, không là story của Epic 15; Epic 15 chỉ có Tra cứu Khách mời để đáp lễ; mô hình dữ liệu Đám tiệc mở rộng được (thêm trường, không đổi gì đã có).
- ~~**Q-EV-2.**~~ Đã giải (08/12/2026, Vuong xác nhận): tổng kết hiện Thu, Chi và Tổng = Thu − Chi theo Giao dịch **đã ghi sổ** (khớp Số dư và Báo cáo), dương màu Thu, âm màu Chi; không gọi là lời/lỗ. Tổng theo danh sách Khách mời hiện riêng để đối chiếu.
- ~~**Q-EV-3.**~~ Đã giải (08/12/2026, Vuong xác nhận): cả Hộ, kể cả Người xem, thấy Đám tiệc và danh sách Khách mời; không có Đám tiệc riêng tư.
- ~~**Q-EV-4.**~~ Đã giải (08/12/2026, Vuong): quà hiện vật chỉ ghi chú; vàng ghi theo số lượng vào Tài khoản vàng, tính vào Thu và Tổng theo giá quy đổi lúc ghi (FR-64, FR-66, FR-67; Epic 16).
- ~~**Q-GOLD-1.**~~ Đã giải (08/12/2026, Vuong xác nhận): tỷ giá Vietcombank (bảng tỷ giá công khai) + ExchangeRate-API bản miễn phí làm dự phòng (ghi công); giá vàng từ bảng giá SJC + một nơi bán dự phòng; mỗi nguồn chỉ bật sau khi kiểm điều khoản sử dụng hoặc xin được phép (§7); giá nhập tay luôn dùng được (FR-68).
- ~~**Q-GOLD-2.**~~ Đã giải (08/12/2026, Vuong xác nhận): định giá vàng theo giá **mua vào** của nơi bán (FR-67).
- ~~**Q-GOLD-3.**~~ Đã giải (08/12/2026, Vuong xác nhận): biểu đồ tài sản ròng định giá vàng ở mọi điểm theo giá hôm nay, không lưu lịch sử giá (FR-67).
- ~~**Q-GOLD-4.**~~ Đã giải (08/12/2026, Vuong xác nhận, đổi so với đề xuất): **có Tài khoản riêng bằng vàng** — Chủ hộ và Người ghi tạo Tài khoản riêng bằng một Loại vàng của Hộ hoặc một Loại vàng riêng do chính mình tạo (bổ sung cùng ngày: mọi Thành viên tạo được Loại vàng cho Tài khoản riêng của mình); riêng tư theo FR-13 không ngoại lệ; Tài khoản vàng vẫn thuộc sổ chung; Loại vàng của Hộ chỉ Chủ hộ tạo, sửa (FR-66).
- **Q-ADS-1.** Có mở quảng cáo cá nhân hoá cho Người dùng đồng ý riêng không? Nếu có: sửa CR-4, thêm mục đích đồng ý "quảng cáo cá nhân hoá" (spine AD-24) và cập nhật chính sách bảo mật. Mặc định đến khi chốt: mọi quảng cáo không cá nhân hoá.
- **Q-ADM-1.** Dấu ngày dùng (FR-71, CR-11) thuộc xử lý cốt lõi (vận hành, an ninh, chống gian lận) hay cần đồng ý riêng như Analytics? **Đã quyết (Vuong chốt 11/12/2026):** thuộc xử lý cốt lõi, không cần đồng ý riêng; nêu trong chính sách bảo mật (CR-11).
- **Q-ADM-2.** Quà tặng và mã ưu đãi đi theo người nhận (như Gói mua, FR-33) hay gắn thẳng vào một Hộ? **Đã quyết (Vuong chốt 11/12/2026):** đi theo người nhận, người nhận áp cho một Hộ.
- **Q-ADM-3.** Giữ dấu ngày dùng bao lâu? Mặc định tạm: 13 tháng, rồi máy chủ xoá.
- **Q-ADS-2.** Mã quảng cáo của Android (Advertising ID) mà SDK AdMob đọc trên Gói Miễn phí: chấp nhận (khai trong mục An toàn dữ liệu của Google Play) hay tắt hẳn? Spine AD-17 trước đây cấm thu Advertising ID; AD-32 cho riêng SDK AdMob đọc nó sau khi đồng ý, chờ chủ sản phẩm xác nhận.
- **Q-NUT-1.** Mục tiêu tuần ở Hôm nay và bảng 7 tuần dùng ★ × 7 (mục tiêu ngày đã áp mức tối thiểu); file Excel có cột "Tối đa / tuần" = (TDEE − thâm hụt/ngày) × 7, chưa áp mức tối thiểu. Hai số chỉ khác khi mức tối thiểu bị chạm. Tạm dùng ★ × 7 `[ASSUMPTION]`.
- ~~**Q-NUT-2.**~~ Đã giải (Vuong chốt 13/12/2026, ngược với đề xuất tạm): Người xem (và Người ghi tạm khoá `[ASSUMPTION]`) tự đánh dấu, đổi lượng món của mình, thêm món phát sinh cho mình và ghi cân của mình, chỉ trên hồ sơ gắn với chính họ; không sửa thực đơn người khác, hồ sơ và mục tiêu (kể cả của mình `[ASSUMPTION]`), Thực phẩm, dấu "Đã mua" `[ASSUMPTION]`, không áp dụng đề xuất AI (FR-72).
- **Q-NUT-3.** Thực phẩm có "Đi chợ?" = Không (Mua sẵn – ăn ngoài) hiện ở mục riêng cuối danh sách đi chợ như file Excel (tạm), hay bỏ hẳn khỏi danh sách? `[ASSUMPTION]`
- **Q-NUT-4.** Nhập lại file Excel: dòng thực đơn đã có giữ bản trong app (tạm), hay lấy bản trong file khi bản trong app chưa sửa từ lần nhập trước? Thực phẩm khác số liệu: mặc định giữ bản trong app `[ASSUMPTION]`.
- **Q-NUT-5.** AI đọc dữ liệu Ăn uống của cả nhà: cần công tắc riêng của Chủ hộ (tạm, mặc định tắt), hay chỉ cần kết nối AI của Hộ? `[ASSUMPTION]`
- ~~**Q-NUT-6.**~~ Đã giải (Vuong chốt 13/12/2026, như đề xuất): người rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản thì hồ sơ gắn với họ cùng thực đơn và nhật ký cân bị xoá hẳn (FR-72).
- **Q-NUT-7.** Câu chữ màn đồng ý dữ liệu sức khoẻ, đoạn chính sách bảo mật, và việc có cần đồng ý riêng của từng người lớn (không chỉ xác nhận của người lập hồ sơ) — cần xác nhận pháp lý trước beta công khai `[ASSUMPTION]`.

## 13. Danh sách giả định

Mỗi dòng tóm tắt một chỗ gắn `[ASSUMPTION]`; khi xác nhận hoặc sửa, sửa tại chỗ gốc trong tài liệu.

**Người dùng, hành trình, thuật ngữ**
- §2 — Phân khúc thương mại hoá là gia đình trẻ VN (kể cả gia đình có người nước ngoài); Tiền chính mặc định VND.
- §2.2 — Người dùng ngoài VN hoặc cần ngôn ngữ thứ ba không thuộc v1.
- §2.3 — Nhân vật và tình huống UJ-1…UJ-6 là minh hoạ; UJ-2 (thanh toán từ "Quỹ chi tiêu nhà") và UJ-3 (bước thẻ tín dụng, Trả góp, nạp Quỹ) đã chỉnh theo mô hình Quỹ mới, chờ anh xác nhận.
- §3 — Người dùng thuộc được nhiều Hộ; AI Ultra Plus gồm mọi quyền lợi Premium; Thành viên trẻ em là dưới 16 tuổi (Q12); nội dung Ngân sách nâng cao (Q4).

**Hộ, Thành viên, Danh mục, Quỹ**
- FR-3 — Chuyển qua lại giữa các Hộ, mỗi lúc chỉ xem một Hộ.
- FR-4 — Lời mời hết hạn sau 7 ngày.
- FR-5 — Người ghi không được quản lý Danh mục; Người ghi tạm khoá vẫn mua được Gói trả phí.
- FR-6 — Giao dịch của Thành viên đã rời được giữ.
- FR-47 — Chủ hộ đánh dấu Thành viên trẻ em khi mời hoặc trong cài đặt; Thành viên trẻ em không thấy quảng cáo, không dùng Trợ lý AI, không làm Chủ hộ.
- FR-12 — Danh mục đã ẩn vẫn hiện ở Giao dịch cũ và trong báo cáo; xoá Danh mục: chuyển cả Thu/Chi trong Tài khoản riêng của người khác, Mẫu, Định kỳ, Thùng rác; xoá cha xoá luôn con; Danh mục mặc định xoá được, Danh mục điều chỉnh thì không; Ngân sách của Danh mục đã xoá bị bỏ; chỉ có Hoàn tác ngay sau khi xoá; không có mục Lịch sử sửa cho Giao dịch được chuyển; cách Money Manager xoá Danh mục (kiểm tra trên máy đang dùng MM).
- FR-13 — Quỹ mới mặc định thuộc nhóm "Quỹ"; lưu trữ Quỹ là ẩn Tài khoản tiền; Quỹ đã lưu trữ không tính vào giới hạn, giới hạn chỉ đếm Quỹ chung; Quỹ chung vượt giới hạn chuyển chỉ đọc nhưng vẫn rút được tiền ra; Số dư Tài khoản riêng không vào tổng của người khác; app ghi chú trên báo cáo rằng con số không gồm Tài khoản riêng của người khác; Giao dịch định kỳ có Tài khoản riêng chỉ do thiết bị chủ Quỹ sinh; Mẫu dùng Tài khoản riêng chỉ chủ Quỹ thấy.

**Tài khoản tiền, Giao dịch, báo cáo**
- FR-7 — Thu/Chi của Tài khoản tiền đã xoá bị ẩn khỏi sổ và báo cáo tới khi khôi phục; khôi phục không giới hạn thời gian; Chuyển khoản với Tài khoản tiền còn dùng vẫn hiện ở phía còn dùng; cách thẻ ghi nợ trừ vào tài khoản liên kết (mọi mục: kiểm tra trên máy đang dùng MM).
- FR-8 — Có Giao dịch điều chỉnh số dư.
- FR-9 — Cách tính số phải trả khi có Trả góp (kiểm tra trên máy đang dùng MM, trước bước kiến trúc).
- FR-10 — Cách tính tài sản ròng (chỉ Tài khoản tiền "Tính vào tổng", nợ, thấu chi âm và dư nợ thẻ tính âm); thấu chi và bất động sản hành xử như Money Manager (kiểm tra trên máy đang dùng MM).
- FR-50 — Bật/tắt Chuyển khoản tính như Chi tính lại cả Chuyển khoản cũ; chuyển ra không tính là Thu (kiểm tra trên máy đang dùng MM); hiện thành dòng riêng theo Tài khoản tiền đích trong báo cáo theo Danh mục (kiểm tra trên máy đang dùng MM); không vào Ngân sách theo Danh mục; thuộc Tài khoản tiền nguồn trong báo cáo theo Tài khoản tiền.
- FR-11 — Lưu mã tiền tệ; không đổi được Tiền chính khi Hộ đã có Giao dịch; nguồn tỷ giá tự động: xem FR-68; Thu/Chi chỉ ghi bằng tiền tệ của Tài khoản tiền (kiểm tra trên máy đang dùng MM); số dư ban đầu quy đổi theo tỷ giá lúc tạo Tài khoản tiền; số chữ số thập phân theo chuẩn tiền tệ, Người dùng không tự chọn.
- FR-14 — Xoá mềm khôi phục được trong 30 ngày; phí chuyển khoản vào Danh mục "Phí" mặc định.
- FR-51 — Bản sao mở ở form để sửa; không chép ảnh, Lịch sử sửa, liên kết định kỳ/Trả góp; để trống phía Tài khoản riêng của người khác.
- FR-52 — Danh sách trường sửa hàng loạt ngoài ngày và ghi chú; nêu số Giao dịch bị bỏ qua.
- FR-15 — Lịch sử sửa là tính năng mới; quy tắc xung đột (giờ thiết bị, xoá thắng sửa, theo cả Giao dịch; đồng hồ nhanh quá 5 phút thì không lưu được lên máy chủ).
- FR-16 — Ghi từ Mẫu không quá 4 thao tác (3 khi Mẫu có sẵn số tiền); các trường của Mẫu; gợi ý ghi chú lấy từ Giao dịch người dùng được xem, đặt lại theo từng người.
- FR-17 — Chỉ thiết bị của Thành viên được ghi sinh lần lặp; "đầu tháng" là đầu Kỳ, lần lặp hiện trước tính vào Số dư theo ngày của nó (kiểm tra trên máy đang dùng MM); ngày 29–31 dùng ngày cuối tháng.
- FR-53 — Chỉ thẻ tín dụng có Trả góp; mua trả góp ngoài thẻ ghi bằng khoản vay (chủ sản phẩm xác nhận 25/11/2026); x/n tính theo chu kỳ sao kê đã chốt; sửa/dừng tính lại phần chưa đến hạn.
- FR-19 — Giới hạn dung lượng ảnh là khác biệt Gói; ảnh đính kèm lúc mất mạng tải lên sau.
- FR-21 — Bản web ghi offline sau lần mở đầu có mạng; khoá bằng PIN trên web, giới hạn tính năng phụ thuộc nền tảng tới P3.
- FR-22 — Widget theo quyền Vai trò, không hiện số tiền khi khoá app bật; các kiểu widget do UX chốt; thông báo ghi nhanh mặc định tắt, theo thiết bị, vuốt bỏ thì hiện lại khi mở app; một ô Cài đặt nhanh "Ghi Chi"; tên lối tắt của bản web bằng tiếng Việt; lối tắt với Người xem; Money Manager có ghi nhanh từ thanh thông báo hay không (kiểm tra trên máy đang dùng MM).
- FR-23 — Đổi ngày bắt đầu Kỳ áp ngay cho cả báo cáo và Ngân sách (kiểm tra trên máy đang dùng MM); ngày đầu tuần mặc định Thứ Hai.
- FR-24 — Báo cáo theo Quỹ hiện cả tiền nạp, rút.
- FR-25 — Lọc nhiều điều kiện lấy giao; hiện tổng của kết quả; màn mở đầu và màu Thu/Chi theo từng Người dùng; tuần đầu/cuối Kỳ bị cắt ở ranh giới Kỳ (kiểm tra trên máy đang dùng MM).
- FR-54 — Dòng Carry-over không vào báo cáo Thu/Chi và Ngân sách; chuỗi bắt đầu từ Kỳ đầu tiên có Giao dịch; chỉ hiện ở cách xem Ngày, Lịch, Tổng kết (cả ba: kiểm tra trên máy đang dùng MM).
- FR-55 — Cả Hộ thấy Ghi chú theo ngày; ghi offline và có trong file xuất.
- FR-26 — Ngân sách sao từ Kỳ trước, không chuyển phần dư.
- FR-27 — Báo cáo nâng cao thuộc Gói trả phí; nội dung so sánh chi tiết các Kỳ (Q4).
- §4.8 — Nhắc Giao dịch định kỳ và cảnh báo Ngân sách (FR-28, FR-29) là tính năng mới, P2.
- FR-56 — Nhắc ghi sổ cài theo thiết bị; có nhắc trên bản web ở P1, ở mức cố gắng.

**Dữ liệu người dùng**
- FR-30 — Nhập lại cùng file không tạo trùng; tài khoản Money Manager ánh xạ được thành Quỹ chung; danh sách phần được nhập và phần phải khai lại bằng tay (theo file xuất thật, 06/12/2026).
- FR-57 — Bộ cột của file Excel mẫu; file Excel xuất dùng cùng bộ cột để nhập lại được.
- FR-31 — Xuất theo khoảng thời gian; mọi Thành viên, kể cả Người xem, xuất được dữ liệu mình được xem; file xuất gồm Ghi chú theo ngày, Trả góp, cài đặt Tài khoản tiền; thời hạn xoá (Q7); Giao dịch của người đã xoá tài khoản đổi tên Người tạo thành "Thành viên cũ"; Chủ hộ xoá tài khoản không bị chặn, quyền Chủ hộ tự chuyển cho Người ghi vào Hộ sớm nhất nếu không chọn (không bao giờ cho Thành viên trẻ em); rút lại đồng ý xử lý như xoá tài khoản.
- FR-49 — Khôi phục từ file xuất là tính năng mới, P2; luôn vào Hộ mới; không khôi phục Thành viên; Tài khoản riêng của người xuất thành Tài khoản riêng của người khôi phục, phía Tài khoản riêng của người khác hiện "Tài khoản riêng" và không mở được.
- §4.10 — Luồng làm quen (FR-32) là tính năng mới, P2.
- §4.15 — Website công khai (FR-48) thành yêu cầu.

**Gói trả phí và quảng cáo**
- FR-33 — Gói ở trạng thái chưa áp khi người mua chưa chọn Hộ; Hộ được áp hai Gói hưởng Gói cao hơn; nâng Gói có hiệu lực ngay, hạ Gói từ chu kỳ thanh toán sau; người mua bị đổi thành Người xem vẫn giữ Gói cho Hộ.
- FR-34 — Chủ hộ chọn từ 7 ngày trước hết hạn và đổi được; mặc định Người ghi vào Hộ sớm nhất giữ quyền ghi; ảnh mới bị chặn khi vượt dung lượng; Lượt AI về mức Miễn phí từ lần đặt lại kế tiếp.
- FR-35 — Bản web chỉ có banner AdSense (29/12/2026); chưa có quảng cáo cá nhân hoá kể cả khi có đồng ý (Q-ADS-1); từng con số tần suất chỉnh từ xa. Vị trí, tần suất và các lần không hiện đã chốt (11/12/2026).
- FR-40 — Video có thưởng tối đa 3 lần mỗi ngày.
- FR-69 — Quà tặng và mã ưu đãi đi theo người nhận (Q-ADM-2).
- FR-70 — Cách tạo lô mã, giới hạn nhập sai.
- FR-71 — Danh sách màn và con số của trang quản trị; không tự thu hồi khi có dấu hiệu gian lận; không hiện tên Hộ.
- §5 — Tài khoản riêng không giới hạn ở Gói Miễn phí; dung lượng ảnh và Báo cáo nâng cao theo Gói; AI Ultra Plus gồm mọi quyền lợi Premium.

**Trợ lý AI**
- FR-37 — Bộ cách viết số tiền đời thường; câu trả lời cho câu hỏi lại không tính Lượt AI.
- FR-39 — Giao dịch đề xuất chưa xử lý tự huỷ lúc 00:00 giờ VN.
- FR-40 — Hạn mức đặt lại 00:00 giờ VN; 1 tin nhắn hoặc 1 ảnh = 1 Lượt AI, kể cả tin ngoài chủ đề và ảnh không đọc được; AI Ultra Plus có ngưỡng sử dụng hợp lý (Q10).
- FR-41 — Học từ chỉnh sửa Danh mục; Tài khoản tiền mặc định là cái dùng gần nhất.
- FR-42 — Đồng ý riêng cho nhà cung cấp AI.
- §4.13 — Thời gian phản hồi AI; hỏi đáp chi tiêu ngoài phạm vi bản đầu (Q9).
- CR-9 — Lịch sử trò chuyện xoá sau 30 ngày.

**Ngôn ngữ**
- §4.16 — MCP mặc định tắt theo Hộ; mã kết nối mặc định 90 ngày, tối đa 365, tối đa 5 mã mỗi Thành viên; Người ghi tạm khoá chỉ đọc; công cụ đọc không trả Số dư/tổng, tối đa 366 ngày mỗi lần; bản đầu không đề xuất phí, khác tiền tệ, Trả góp, định kỳ, tách, ảnh, điều chỉnh số dư, sửa hàng loạt; đề xuất tự huỷ sau 7 ngày, tối đa 100 đề xuất chờ; 60 lần gọi/phút; ≤ 3 giây cho công cụ đọc.
- §4.14 — Thị trường vẫn là VN; ngôn ngữ theo từng Người dùng; giao diện chịu được chữ dài hơn 40%; quy tắc đủ hai ngôn ngữ áp dụng từ P2.
- FR-43 — P1 tiếng Việt hoàn chỉnh, tiếng Anh có thể chưa đủ, ngôn ngữ chưa hỗ trợ mặc định tiếng Việt; từ P2 mặc định tiếng Anh.
- FR-44 — Danh mục mặc định theo ngôn ngữ người tạo Hộ, không tự dịch.
- FR-45 — Cách hiểu dấu phân cách trong ô số tiền, kể cả dấu thập phân của tiền tệ có phần lẻ.
- FR-46 — Trợ lý AI song ngữ ngay khi ra mắt.
- CR-2 — Bản tiếng Việt của văn bản pháp lý có giá trị khi khác nhau.

**Đám tiệc**
- FR-62 — Danh sách loại gợi ý và loại tự thêm suy ra từ dữ liệu; trạng thái Sắp tới/Đã qua/Đã xong; xoá Đám tiệc không xoá Giao dịch đã gắn; Đám tiệc thuộc sổ chung, chưa có Đám tiệc riêng tư (Q-EV-3, Vuong xác nhận 08/12: cả Hộ kể cả Người xem thấy).
- FR-63 — Chuyển khoản không gắn Đám tiệc; bộ lọc Báo cáo có "Không tính Đám tiệc".
- FR-64 — Quan hệ gợi ý theo loại Đám tiệc; 1.000 Khách mời mỗi Đám tiệc; Tiền mừng vào sổ bằng vài khoản Thu theo Tài khoản tiền, không mỗi Khách mời một Giao dịch; không thu số điện thoại, địa chỉ, ngày sinh. Quà hiện vật chỉ ghi chú, vàng vào Tài khoản vàng (Q-EV-4, Vuong 08/12).
- FR-65 — Tổng = Thu − Chi theo Giao dịch gắn Đám tiệc đã ghi sổ, không gọi là lời/lỗ (Q-EV-2, Vuong xác nhận 08/12); NFR ≤ 1 giây.
- §7 — Hộ tự ghi danh sách Khách mời không cần đồng ý của từng Khách mời (cần xác nhận pháp lý).
- §9.1 — Đám tiệc thuộc P1 (làm sau Epic 14 — Vuong xác nhận 08/12); §9.4 — Sổ đi đám ở backlog (Q-EV-1, Vuong xác nhận 08/12).

**Vàng và giá thị trường**
- FR-66 — Không bật Chuyển khoản tính như Chi; không tính lãi/lỗ khi bán. Tài khoản riêng bằng vàng: không làm Tài khoản nhận tiền mặc định; không có Quỹ chung bằng vàng. Loại vàng riêng: không Tự áp dụng giá thị trường; không xoá được, mất cùng vùng riêng; Quỹ có Loại vàng riêng chỉ chuyển ra tới Tài khoản riêng của chính mình. (Đã xác nhận, không còn là giả định — Vuong 08/12: Tài khoản vàng ở sổ chung, có Tài khoản riêng bằng vàng, Loại vàng của Hộ chỉ Chủ hộ tạo, mọi Thành viên tạo được Loại vàng riêng cho Tài khoản riêng của mình (Q-GOLD-4); "khoản riêng" là một dòng tài sản riêng; đơn vị nhỏ và đơn vị không đổi sau khi tạo.)
- FR-68 — Tỷ giá theo giá mua chuyển khoản của Vietcombank; NFR ≤ 2 giờ. (Đã xác nhận, Vuong 08/12: giá mua vào cho vàng (Q-GOLD-2), biểu đồ theo giá hôm nay (Q-GOLD-3), mỗi giờ 07:00–22:00, tự áp dụng mặc định tắt, ngưỡng 24/72 giờ và 15%/5%.)
- §9.1 — vàng thuộc P1, Epic 16 sau Epic 15. (§7 nguồn giá đã xác nhận, Q-GOLD-1, Vuong 08/12.)

**Ăn uống**
- FR-72 — Lối vào và thẻ ở hub, không thêm ô thanh dưới; Người ghi tạm khoá tự ghi như Người xem; Người xem không sửa mục tiêu của mình, không đánh dấu "Đã mua", xoá được món phát sinh của mình (Q-NUT-2 đã chốt phần còn lại); câu chữ màn đồng ý (Q-NUT-7).
- FR-73 — Tối đa 10 hồ sơ mỗi Hộ, một hồ sơ mỗi Thành viên; ngưỡng BMI theo file Excel; hồ sơ không giảm cân dùng max(TDEE, mức tối thiểu); "Bắt đầu chặng mới"; thông báo một lần cho người được gắn hồ sơ.
- FR-74 — Không có bộ Thực phẩm mặc định.
- FR-75 — Chép thực đơn một ngày.
- FR-76 — Mục "Mua sẵn / ăn ngoài" (Q-NUT-3); định dạng chữ gửi qua Zalo.
- FR-77 — Ngưỡng 0,2 kg; các cột của bảng 7 tuần; mục tiêu tuần = ★ × 7 (Q-NUT-1).
- FR-78 — Nhập lại giữ bản trong app, thực phẩm khác số liệu mặc định giữ (Q-NUT-4); hoàn tác không gỡ cập nhật; không xuất Excel ở P1.
- FR-79 — Công tắc AI riêng của module (Q-NUT-5).
- NFR riêng — ngưỡng 1 giây với 2 năm thực đơn.
- §7, CR-12 — câu chữ đồng ý và chính sách; cần xác nhận pháp lý.
- §9.1 — Ăn uống thuộc P1, Epic 21–23 chạy ngay sau Epic 16, trước Story 9.5 và Epic 20 (Vuong 13/12).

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
- §11 — Chủ sản phẩm tự dùng bản đang làm song song với Money Manager trước khi đưa cả nhà, để giảm rủi ro của P1 phát hành một lần.
