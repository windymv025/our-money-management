# Đánh giá chất lượng PRD — OurMoney

*Rubric: `.claude/skills/bmad-prd/assets/prd-validation-checklist.md` · Đối tượng: `prd.md` + `addendum.md` · Mức rủi ro: ra mắt thương mại · Đường làm: Fast path (các `[ASSUMPTION]` ở §13 và câu hỏi ở §12 là có chủ đích; chỉ nêu những cái chặn giai đoạn).*

## Nhận định tổng thể

PRD có luận điểm rõ và trung thực: sổ chung có phân quyền và đồng bộ tức thì, cố ý đẩy tự nhập ngân hàng xuống backlog. Thuật ngữ chặt, FR/UJ/SM/NFR/CR đánh số liền mạch, có chỉ số đối trọng, và có ranh giới P1/P2/P3 cho từng FR. Phần lớn FR có hệ quả kiểm thử được. Rủi ro nằm ở bốn chỗ chặn giai đoạn. (1) Nền tảng P1 dựa trên giả định chưa xác nhận về điện thoại của gia đình (Q8), trong khi cổng SM-1 cần cả hai người lớn. (2) Quyền riêng tư của Quỹ riêng chưa nói rõ có được thực thi ở máy chủ không, nên kiến trúc dữ liệu chưa có đầu vào. (3) Quyền lợi Gói "thuộc về Hộ" nhưng giao dịch mua lại gắn với tài khoản cửa hàng của một người, và PRD chưa nói gì khi người mua rời Hộ. (4) Quảng cáo và dữ liệu trẻ em mở ở P2 trước khi có yêu cầu về đồng ý của cha mẹ (P3). Nên sửa trước khi chuyển sang UX và kiến trúc: PRD không cần viết lại, chỉ cần vá các điểm này.

## Decision-readiness (sẵn sàng ra quyết định) — adequate

Quyết định được ghi thành quyết định, có người chịu trách nhiệm: "quyết định của chủ sản phẩm" ở §5 (giá trị cốt lõi của Premium, AI Ultra Plus) và §9.4 (F10 xuống backlog, kèm lý do: đối thủ đã có, rủi ro chính sách Google Play, không làm được trên iOS). Đánh đổi có ghi rõ cái được và cái mất. Ví dụ ở §5: "Vợ chồng dùng miễn phí trọn vẹn…", tức là chấp nhận phần lớn Hộ mục tiêu không bao giờ trả tiền chỉ vì số Thành viên. Câu hỏi mở ở §12 đều là câu hỏi thật. Q9 được chuyển đúng chỗ sang addendum §5 cho kiến trúc.

Điểm yếu: chỉ có **một** `[NOTE FOR PM]` (pháp lý, §7). Mấy chỗ căng thẳng thật lại không có callout: Chủ hộ xem được Quỹ riêng của vợ/chồng (FR-13); Trợ lý AI gọi qua máy chủ, phá nguyên tắc "Functions chỉ nhận webhook" (addendum §8); 5 Lượt AI/ngày miễn phí được bù bằng quảng cáo không cá nhân hoá. Riêng Q8 là câu hỏi chặn P1 nhưng đang nằm lẫn giữa các câu hỏi ít gấp.

### Findings
- **high** Nền tảng P1 dựa trên câu hỏi chưa trả lời (§9.1, §12 Q8, SM-1) — §9.1 giả định "gia đình dùng Android; iOS từ P3", trong khi Q8 vẫn hỏi "Gia đình tác giả dùng Android hay iPhone". SM-1, cổng duy nhất sang P2, đòi "cả hai người lớn… chỉ ghi trên OurMoney trong 4 tuần". UJ-1 mới chỉ nói Minh dùng Android; điện thoại của Lan chưa ai nói. Nếu Lan dùng iPhone thì phạm vi P1, chi phí (addendum §6: 35,5 so với 135 USD) và thứ tự epic đều thay đổi; bản web PWA có thể thay được không thì PRD chưa bàn. *Fix:* Chốt Q8 trước khi sang kiến trúc. Nếu có iPhone, ghi rõ PWA có phải là đường dùng P1 chấp nhận được cho người đó không (cần xét: offline, khoá sinh trắc học FR-2, thông báo đẩy).
- **low** Thiếu `[NOTE FOR PM]` ở các chỗ căng thẳng thật (FR-13, §5, addendum §8) — *Fix:* Thêm callout ở ba chỗ trên để người duyệt thấy đây là đánh đổi có chủ đích.

## Substance over theater (thực chất, không trang trí) — strong

Tầm nhìn (§1) cụ thể cho bối cảnh VN: nhiều ngân hàng, MoMo/ZaloPay, chuyển khoản giữa ví bị đếm trùng. Không thể bê nguyên sang PRD khác. Phần khác biệt cạnh tranh trung thực: chủ động thừa nhận "đối thủ… đã có tính năng đọc thông báo ngân hàng". Nhân vật (Minh, Lan, Bin, bà ngoại) đều có tác dụng: mỗi người gánh một Vai trò và một ranh giới Gói, chứ không để trang trí. NFR phần lớn có ngưỡng (NFR-2 ≤ 5 giây/95%, NFR-9 RPO 24 giờ, NFR-10 99,5%).

### Findings
- **low** Vài NFR còn mang tính khuôn mẫu (§6 NFR-5, NFR-6, NFR-11) — "phục vụ hàng nghìn Hộ mà không phải thay kiến trúc" không có tải đỉnh hay số Thành viên/Giao dịch mỗi Hộ. "mã hoá khi truyền và khi lưu" là mặc định của hạ tầng. NFR-11 "hỗ trợ cỡ chữ hệ thống" không có mức cụ thể. *Fix:* Ghi ngưỡng cụ thể (ví dụ số Hộ × Giao dịch/năm; cỡ chữ tới 200% không vỡ luồng ghi), hoặc bỏ NFR-6 nếu không thêm được gì.

## Strategic coherence (nhất quán chiến lược) — adequate

Luận điểm rõ và được giữ suốt tài liệu. P1 là MVP giải quyết vấn đề cho chính gia đình tác giả. SM-3 ("≥ 60% Hộ hoạt động có ≥ 2 Thành viên cùng ghi") đo đúng luận điểm, không phải đếm hoạt động suông. Có chỉ số đối trọng SM-C1…C4 khớp với từng SM. Rủi ro §11 bám vào FR/SM.

Có lực kéo thứ hai: Trợ lý AI chiếm một đoạn tầm nhìn (§1) và một gói giá riêng (AI Ultra Plus), nhưng không phục vụ luận điểm "sổ chung". AI Ultra Plus kiếm tiền từ AI, không từ sổ chung. Không sai, nhưng P3 bị dồn rất nhiều thứ: iOS, thanh toán, giới hạn Gói, AI, đa tiền tệ, báo cáo nâng cao, CR-8, CR-9. P3 lại không có cổng ra hay tiêu chí hoàn thành.

### Findings
- **medium** P3 quá tải và không có cổng (§9.3) — P1 và P2 đều có "Cổng sang…", P3 thì không. Sáu nhóm tính năng lớn ra cùng lúc, nên khi SM-4 hụt sẽ không biết nguyên nhân (Premium, giới hạn Gói hay AI). *Fix:* Thêm tiêu chí ra mắt cho P3, hoặc tách P3a (iOS + thanh toán + giới hạn Gói) và P3b (Trợ lý AI + AI Ultra Plus).
- **medium** Kinh tế của Lượt AI miễn phí chưa được kiểm chứng (§5, FR-40, SM-C4, addendum §8) — Gói Miễn phí có 5 Lượt AI/ngày, nguồn bù là quảng cáo "vừa phải", "không cá nhân hoá" và không có trên web. SM-C4 đòi chi phí AI của Hộ miễn phí thấp hơn doanh thu quảng cáo mỗi Hộ, nhưng cả hai con số đều chưa có (addendum §8 tự ghi "Bổ sung… khi có số"). *Fix:* Ghi rõ hạn mức miễn phí là tạm thời, chỉnh qua FR-36, và đặt việc ước tính chi phí mỗi Lượt AI làm điều kiện trước khi chốt Q2.

## Done-ness clarity (rõ thế nào là xong) — adequate

Phần lớn FR có hệ quả kiểm thử được, và có chỗ rất tốt: FR-4 (Lời mời chờ chiếm chỗ), FR-17 (không sinh trùng giữa thiết bị), FR-33 (Premium áp dụng "trong vòng 1 phút"), FR-34 (quy tắc chọn Người ghi khi hết hạn), FR-40 (cái gì tính và không tính Lượt AI). Còn lại một số FR chưa có tiêu chí và vài quy tắc mơ hồ đúng ở chỗ kiến trúc cần quyết.

### Findings
- **medium** Quy tắc "bản sửa sau cùng" chưa xác định (FR-15, UJ-2) — "sau cùng" tính theo giờ thiết bị lúc sửa hay theo thứ tự máy chủ nhận? Chưa có quy tắc cho trường hợp sửa và xoá cùng lúc, hay giữ phần nào khi hai bên sửa hai trường khác nhau. Tiêu chí này quyết định cách đồng bộ, và FR-15 lại nằm trong P1. *Fix:* Ghi một quy tắc kiểm thử được, ví dụ: "theo thời điểm sửa trên thiết bị; xoá thắng sửa; giải quyết theo cả Giao dịch, không theo từng trường".
- **medium** Đăng xuất và quên PIN có thể làm mất Giao dịch chưa đồng bộ (FR-1, FR-2, NFR-1) — FR-1 "Đăng xuất xoá dữ liệu Hộ đã lưu trên thiết bị"; FR-2 "Quên PIN thì đăng nhập lại… không mất dữ liệu". Ghép hai câu này thì Giao dịch ghi offline chưa đồng bộ sẽ mất, trái với NFR-1. *Fix:* Thêm hệ quả: chặn hoặc cảnh báo đăng xuất khi còn Giao dịch chờ đồng bộ; luồng quên PIN giữ lại hàng chờ.
- **medium** Một số FR không có hệ quả kiểm thử được (FR-10, FR-12, FR-22, FR-25, FR-26, FR-27; FR-21 "tận dụng màn hình rộng") — các FR này chỉ có câu mô tả. Ví dụ FR-12 không nói ẩn Danh mục thì Giao dịch cũ hiện ra sao; FR-26 không nói Ngân sách có chuyển sang Kỳ sau không. *Fix:* Thêm ít nhất một hệ quả kiểm thử được cho mỗi FR, ưu tiên các FR thuộc P1 (FR-12, FR-25).
- **low** FR-17 chưa rõ về thiết bị sinh lần lặp — "khi có thiết bị đầu tiên online" nghĩa là online hay phải mở app? Thiết bị của Người xem có được sinh Giao dịch không, khi Người xem không có quyền ghi (FR-5)? *Fix:* Ghi rõ điều kiện kích hoạt và Vai trò tối thiểu của thiết bị sinh lần lặp.
- **low** FR-23 chưa nói Ngân sách xử lý thế nào khi đổi ngày bắt đầu Kỳ — báo cáo cũ được tính lại, còn Ngân sách đã đặt cho Kỳ cũ hoặc Kỳ hiện tại thì chưa có quy tắc. *Fix:* Thêm một hệ quả.
- **low** FR-40 "tạm chậm lại" chưa đo được — chưa có ngưỡng (Q11) và chưa định nghĩa "chậm lại" (độ trễ? hàng đợi?). Chỉ chặn P3. *Fix:* Định nghĩa hành vi cụ thể khi chốt Q11.

## Scope honesty (trung thực về phạm vi) — adequate

Phần này phần lớn là mạnh: Non-Goals (§8) có tác dụng thật (không giữ tiền, không mã hoá đầu-cuối, AI không tự ghi). Có "Ngoài phạm vi bản đầu" cho AI và đa ngôn ngữ. Mỗi FR đều được gán đúng một giai đoạn trong §9 (đã đối chiếu FR-1…FR-46, không sót FR nào). Mật độ mục mở cao (khoảng 45 giả định, 12 câu hỏi), nhưng là có chủ đích theo Fast path và được lập chỉ mục. Điểm trừ: thứ tự giai đoạn giữa các yêu cầu pháp lý và tính năng chưa khớp, và một mâu thuẫn ngôn ngữ ở P1.

### Findings
- **high** Quảng cáo và dữ liệu trẻ em mở ở P2, nhưng bảo vệ trẻ em đợi đến P3 (FR-35 P2, CR-8 P3, UJ-4, FR-4) — Người xem là con (Bin, 12 tuổi) có thể vào Hộ từ P1. Quảng cáo bật ở P2 beta công khai, nhưng "có sự đồng ý của cha mẹ" và "Thành viên trẻ em không thấy quảng cáo" mãi đến P3 mới làm. Ngoài ra không FR nào thu thông tin tuổi hay đánh dấu Thành viên là trẻ em, nên CR-8 không thực thi được. Cũng mâu thuẫn với `[NOTE FOR PM]` §7 đòi xác nhận pháp lý "trước khi mở beta công khai". *Fix:* Đưa CR-8 lên P2 (hoặc không cho Người xem dưới tuổi luật định ở P2). Thêm FR đánh dấu Thành viên là trẻ em, kèm hệ quả: không quảng cáo, lưu bằng chứng đồng ý của cha mẹ.
- **medium** Mâu thuẫn về ngôn ngữ ở P1 (§4.14 NFR, §9.1, §9.2, Q12) — NFR của §4.14 viết "Tính năng nào ra mắt cũng phải có đủ cả hai ngôn ngữ; không phát hành màn hình chỉ có một ngôn ngữ", trong khi §9.1 chỉ có "tiếng Việt hoàn chỉnh" và §9.2 đợi đến P2 mới có tiếng Anh. Q12 vẫn hỏi lại chuyện này. Người viết story sẽ không biết tiêu chí nào áp dụng cho P1. *Fix:* Ghi NFR đó là "áp dụng từ P2", hoặc chốt Q12.
- **medium** Hậu quả của việc rút lại đồng ý chưa được định nghĩa (CR-1, P1) — CR-1 yêu cầu "rút lại được", nhưng không nói rút lại thì sao: khoá tài khoản? xoá dữ liệu (FR-31)? còn ở trong Hộ không? Đây là yêu cầu P1 về dữ liệu nhạy cảm. *Fix:* Thêm hệ quả, ví dụ "rút lại = đề nghị xoá tài khoản theo FR-31, có màn hình xác nhận".
- **medium** Thời hạn xoá dữ liệu (Q7) chưa chốt nhưng CR-3 thuộc P1, và chưa tính tới bản sao lưu (FR-31, NFR-9) — kiến trúc cần biết dữ liệu đã xoá còn được nằm trong bản sao lưu bao lâu. *Fix:* Chốt Q7 kèm quy tắc cho bản sao lưu trước bước kiến trúc.
- **low** CR-5 (nhật ký thao tác quản trị) không có FR nào tương ứng, cũng không nói "quản trị" là Chủ hộ hay Chủ sản phẩm. *Fix:* Thêm FR cho P2 hoặc làm rõ phạm vi.

## Downstream usability (dùng được cho bước sau) — adequate

Thuật ngữ (§3) rất tốt: tách được "Tài khoản tiền" khỏi tài khoản đăng nhập; định nghĩa rõ Giao dịch đề xuất, Lượt AI, Gói thuộc về Hộ. ID liền mạch, các tham chiếu chéo đều trỏ đúng chỗ. Mỗi FR mở đầu bằng "Realizes UJ-x". Addendum tách đúng phần công nghệ ra khỏi PRD và tự nêu những câu hỏi kiến trúc phải trả lời. Có ba lỗ hổng mà kiến trúc và story sẽ vấp phải.

### Findings
- **high** Quyền riêng tư của Quỹ riêng chưa nói rõ phạm vi thực thi (FR-13, FR-5, FR-15, FR-24, FR-25, FR-31, addendum §4) — FR-13 viết "Chi tiết Quỹ riêng chỉ chủ Quỹ và Chủ hộ xem được; Thành viên khác… không thấy tên Quỹ riêng". FR-5 thì yêu cầu thực thi quyền "phía máy chủ", nhưng chỉ ở cấp Vai trò. Chưa rõ quy tắc Quỹ riêng có phải chặn ở máy chủ không. Nếu có, thì Giao dịch mang `fund_id`, Lịch sử sửa mà "Mọi Thành viên" xem được (FR-15), báo cáo và lọc theo Quỹ (FR-24, FR-25), file xuất (FR-31) đều làm lộ Quỹ riêng; mà Security Rules ở addendum §4 "chỉ kiểm tra quyền theo Vai trò". Câu trả lời này quyết định mô hình dữ liệu ngay từ P1. *Fix:* Ghi rõ đây là ẩn trên giao diện hay bảo mật ở máy chủ. Liệt kê các bề mặt phải ẩn (Lịch sử sửa, báo cáo, lọc, xuất), và cân nhắc thêm `[NOTE FOR PM]` về việc Chủ hộ xem được Quỹ riêng của vợ/chồng.
- **high** Ai sở hữu quyền lợi Gói khi người mua rời Hộ (FR-33, FR-34, FR-6, §3 "Gói") — Gói "thuộc về Hộ", nhưng gói đăng ký trên cửa hàng gắn với tài khoản Google Play/App Store của người mua, và cả Người ghi cũng mua được. Chưa có quy tắc cho các trường hợp: người mua rời Hộ hoặc bị xoá; người mua bị hạ thành Người xem; người mua thuộc nhiều Hộ (Hộ nào được Premium, có chuyển sang Hộ khác được không); người mua xoá tài khoản (FR-31); ai huỷ hoặc gia hạn được. Phần này quyết định cách định danh người dùng với RevenueCat và mô hình quyền lợi. *Fix:* Thêm hệ quả vào FR-33 và FR-6, ví dụ: "Gói gắn với Hộ được chọn lúc mua; người mua rời Hộ thì Gói vẫn giữ tới hết kỳ thanh toán rồi không tự gia hạn cho Hộ đó…".
- **medium** Ma trận quyền FR-5 mâu thuẫn với FR-13 — bảng FR-5 ghi Người ghi "Quản lý Tài khoản tiền, Quỹ, Danh mục: Không", còn FR-13 cho "mọi Thành viên có thể tạo Quỹ riêng của mình (trừ Người xem)". Security Rules và test phân quyền sẽ lấy bảng FR-5 làm nguồn. *Fix:* Tách cột "Quỹ chung" và "Quỹ riêng (của mình)" trong bảng FR-5.
- **medium** Xoá tài khoản của Chủ hộ chưa được định nghĩa (FR-6, FR-31) — FR-6 đòi Chủ hộ chuyển quyền trước khi rời Hộ, nhưng FR-31 cho Người dùng xoá tài khoản mà không nói gì về trường hợp người đó là Chủ hộ của một Hộ còn người khác. *Fix:* Thêm hệ quả: chặn xoá cho tới khi chuyển quyền, hoặc tự chuyển cho Thành viên vào sớm nhất.
- **medium** "người ghi" (viết thường) trùng với Vai trò "Người ghi" (FR-24, FR-25, FR-31, FR-6) — "theo người ghi", "tên người ghi" ở đây nghĩa là người tạo Giao dịch (có thể là Chủ hộ), không phải Vai trò. Bước sau rút trích theo thuật ngữ sẽ hiểu nhầm. *Fix:* Thêm thuật ngữ "Người tạo" (khớp với `created_by`) và thay ở các chỗ trên.
- **low** FR-20 ghi "Thành viên có thể… tạo, sửa Giao dịch khi mất mạng", tức là gồm cả Người xem, mâu thuẫn với FR-5. *Fix:* Đổi thành "Chủ hộ và Người ghi".

## Shape fit (hợp dạng sản phẩm) — strong

Đây là sản phẩm tiêu dùng, đứng đầu chuỗi (UX → kiến trúc → story). UJ có nhân vật cụ thể, mỗi UJ có bối cảnh, cao trào và ngoại lệ, và đều gánh việc thật: UJ-2 cho offline và xung đột, UJ-4 cho ranh giới Gói và hết hạn, UJ-6 cho AI. Phần tách công nghệ sang addendum đúng mức. Không bị quá hình thức, cũng không thiếu.

### Findings
- **low** UJ-6 không khớp với UJ-4 — UJ-6 kết thúc bằng "Hộ còn 3/5 lượt hôm nay" (mức Miễn phí), trong khi ở UJ-4 nhà Minh đã mua Premium (50 lượt theo FR-40). *Fix:* Đổi thành "Hộ còn 47/50 lượt" hoặc ghi rõ UJ-6 diễn ra trước UJ-4.

## Mechanical notes

- **Lệch thuật ngữ:** "người ghi" thường và "Người ghi" (đã nêu ở trên). "Kỳ" (kỳ báo cáo) bị dùng lẫn với "kỳ thanh toán" (FR-33) và "số dư đầu kỳ" (§3, FR-7). "tag" (FR-14, FR-25), "Giao dịch điều chỉnh" (FR-8), "Chủ sản phẩm" (FR-36) và "Gói trả phí" chưa có trong §3. "Thành viên được ghi" (§5) và "người được ghi" (§4.2) chưa thống nhất.
- **Tính liền mạch của ID:** FR-1…FR-46, UJ-1…UJ-6, NFR-1…NFR-12, CR-1…CR-9, SM-1…SM-8, SM-C1…SM-C4, Q1…Q12 đều liền, không trùng. Mọi FR đều thuộc đúng một giai đoạn ở §9; FR-11 cố ý thuộc cả P1 (lưu mã tiền tệ) lẫn P3 (ngoại tệ). FR-4 và FR-13 (P1) có các ý về giới hạn Gói chỉ áp dụng từ P3, chỉ được ghi gộp ở §9.1 ("Chưa áp giới hạn Gói"). Nên gắn nhãn `(từ P3)` ngay tại từng ý.
- **Đối chiếu chỉ mục giả định:** gần như đủ. Còn thiếu ở §13: `[ASSUMPTION]` ở §2.2 (người dùng ngoài VN không thuộc v1) và ở FR-3 (chuyển qua lại giữa các Hộ, mỗi lúc chỉ xem một Hộ); ô "Lớn hơn"/"Như Premium" về dung lượng ảnh ở §5 mới chỉ được gộp gián tiếp vào FR-19. SM-5 không gắn tag inline nhưng nằm trong khoảng "SM-1…SM-8" của chỉ mục.
- **Lệch nhỏ:** FR-20 "trong vòng 5 giây" không có phân vị, còn NFR-2 ghi "ở 95% trường hợp". Nên trỏ FR-20 về NFR-2 thay vì nhắc lại con số.
- **Nhân vật trong UJ:** UJ nào cũng có nhân vật cụ thể. Nhân vật là minh hoạ, đã được gắn `[ASSUMPTION]`.
- **Đủ mục theo mức rủi ro:** đủ: tầm nhìn, người dùng, JTBD, UJ, thuật ngữ, FR, NFR, pháp lý, Non-Goals, lộ trình, SM kèm đối trọng, rủi ro, câu hỏi mở, chỉ mục giả định. Còn thiếu cổng ra của P3 (đã nêu ở trên).
