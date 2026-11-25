# Trích xuất UX từ PRD + Addendum — OurMoney

Nguồn:
- `prd.md` = `_bmad-output/planning-artifacts/prds/prd-our-money-management-2026-11-24/prd.md` (status: final, 2026-11-24)
- `addendum.md` = cùng thư mục

Quy ước: trích trung thành; `[ASSUMPTION]` là nhãn gốc của PRD; `[SUY LUẬN]` là phần do người trích suy ra, chưa có trong nguồn.

---

## 1. Sản phẩm tóm tắt + stakes

- OurMoney (tên tạm, Q1) là "một cuốn sổ chi tiêu chung cho cả hộ gia đình": vợ chồng (sau này cả con) cùng ghi một sổ, thấy cùng con số trên mọi thiết bị trong vài giây, kể cả khi ghi lúc mất mạng; mỗi người có vai trò (người quản lý, người ghi, người chỉ xem). (prd.md §1)
- Giải quyết: nhiều ngân hàng/MoMo/ZaloPay/tiền mặt, mỗi người một app → ghi trùng, chuyển khoản bị đếm trùng, cuối tháng không ai chắc số nào đúng. Một sổ duy nhất, chuyển khoản nội bộ là một bản ghi, đối chiếu trên máy tính. (prd.md §1)
- Có Trợ lý AI: nhắn "vừa ăn sáng hết 20k" hoặc chụp hoá đơn → Giao dịch đề xuất, người dùng chỉ xác nhận. (prd.md §1, §4.13)
- Điểm khác biệt cạnh tranh: "sổ chung có phân quyền và đồng bộ tức thì", không phải tự động nhập. (prd.md §1)

**Stakes:** khởi đầu là dùng nội bộ cho gia đình tác giả (P1, Google Play testing track) → beta công khai (P2) → **consumer thương mại** (P3: quảng cáo + Gói trả phí). Dữ liệu tài chính được luật VN xếp là **dữ liệu cá nhân nhạy cảm** (Luật 91/2025/QH15, NĐ 356/2025/NĐ-CP) → có yếu tố **regulated** (đồng ý, xoá tài khoản, trẻ em, chuyển dữ liệu ra nước ngoài; phạt tới 5% doanh thu). (prd.md §1, §7, §9)

## 2. Personas / nhân vật

Người dùng chính: "gia đình trẻ ở Việt Nam có từ 2 người cùng chi tiêu, dùng nhiều tài khoản ngân hàng và ví điện tử, muốn biết tiền chung đi đâu"; người dùng đầu tiên là gia đình tác giả; phục vụ cả gia đình có thành viên người nước ngoài (giao diện Việt + Anh). `[ASSUMPTION]` (prd.md §2)

Nhân vật minh hoạ (prd.md §2.3, gắn `[ASSUMPTION: tên và hoàn cảnh là minh hoạ ... anh nên thay bằng tình huống thật của gia đình]`):
- **Minh** — Chủ hộ, dùng Android và laptop.
- **Lan** — vợ, Người ghi, dùng iPhone; ở P1–P2 ghi sổ qua bản web trên trình duyệt điện thoại (FR-21).
- **Bin** — con 12 tuổi, Người xem (Thành viên trẻ em, UJ-4).
- **bà ngoại** — xuất hiện trong UJ-4, Người ghi (sau khi Hộ mua Premium).
- Hộ minh hoạ: **"Nhà Minh"**.

Vai người khác (không phải persona người dùng cuối): **Chủ sản phẩm** (anh Vương) — vận hành, cấu hình từ xa (prd.md §0, §3, FR-36).

Không phải người dùng v1: doanh nghiệp/hộ kinh doanh/kế toán; đầu tư/chứng khoán/tiền số; ngoài VN hoặc cần ngôn ngữ thứ ba `[ASSUMPTION]`; người chỉ cần tự động nhập ngân hàng. (prd.md §2.2)

JTBD (prd.md §2.1): ghi khoản chi trong vài giây kể cả offline; biết số dư thật từng tài khoản/quỹ; ghi bằng câu nhắn hoặc ảnh; chuyển tiền giữa ví không sai tổng; cuối kỳ đối chiếu trên máy tính; vợ chồng cùng nhìn một con số; cho con xem mà không sợ con sửa sổ; "yên tâm rằng sổ đúng; không bị quảng cáo làm phiền lúc đang ghi"; bỏ app cũ không mất lịch sử nhiều năm.

## 3. User journeys (prd.md §2.3)

- **UJ-1. Minh chuyển cả nhà từ Money Manager sang trong một buổi tối.** Cài app Android → đăng nhập Google → đồng ý xử lý dữ liệu → tạo Hộ "Nhà Minh" → chọn ngày bắt đầu Kỳ = ngày 5 → nhập Excel từ Money Manager, xem trước, thấy 3 dòng lỗi chỉ rõ, sửa ánh xạ Danh mục, xác nhận → gửi link mời qua Zalo cho Lan (Người ghi). Cao trào: Lan bấm link trên iPhone, bản web mở, đăng nhập, thấy đúng Số dư. Kết: Lan ghim bản web lên màn hình chính. Ngoại lệ: Danh mục không khớp → đề xuất tạo mới hoặc gộp.
- **UJ-2. Lan ghi tiền đi chợ dưới hầm siêu thị không có sóng.** Mở bản web đã ghim, nhập PIN → chạm Mẫu giao dịch "Đi chợ" (điền sẵn Danh mục, Tài khoản tiền MoMo, Quỹ "Chi tiêu nhà") → gõ `350+42`, ô tự cộng → lưu. Giao dịch hiện ngay với dấu "chờ đồng bộ", dấu biến mất khi có mạng. Ngoại lệ: hai người cùng sửa offline → bản muộn hơn được giữ (FR-15), Lịch sử sửa hiện cả hai phiên bản.
- **UJ-3. Minh đối chiếu cuối kỳ trên laptop.** Sao kê Techcombank một tab, OurMoney web tab khác → lọc theo Tài khoản tiền trong Kỳ → so từng dòng → phát hiện thiếu khoản → ghi Chuyển khoản nội bộ Techcombank → MoMo → xem báo cáo theo Danh mục, theo Quỹ (từ P2: Ngân sách vs thực chi, FR-26) → xuất CSV. Kỳ mới tự bắt đầu ngày 5.
- **UJ-4. Bin vào xem sổ miễn phí, bà ngoại cần ghi thì nhà mua Premium.** *(từ P3)* Mời Bin vai Người xem, đánh dấu Thành viên trẻ em, xác nhận đồng ý cha mẹ (FR-47) → Bin không thấy chi tiết Quỹ riêng của bố mẹ, không có nút ghi, không thấy quảng cáo. Mời bà ngoại → app báo Hộ đã đủ 3 Thành viên Gói Miễn phí, giới thiệu Gói trả phí → Minh mua Premium năm qua Google Play, áp cho Hộ → mời bà ngoại. Cao trào: quảng cáo biến mất trên máy Minh và Lan. Kết: Gói, người mua, ngày hết hạn hiện trong cài đặt Hộ. Ngoại lệ: Premium hết hạn → về Miễn phí (FR-34), Minh chọn 1 Người ghi giữ quyền ghi, người kia thành Người ghi tạm khoá.
- **UJ-5. Lan không quên tiền học của Bin.** Tạo Giao dịch định kỳ "Học phí Bin" ngày 10 hằng tháng → ngày 9 nhận thông báo nhắc (P2, FR-28) → bỏ qua riêng lần tháng 6 không sửa cả chuỗi.
- **UJ-6. Lan ghi bằng một câu nhắn và một tấm ảnh.** *(từ P3)* Mở app → chạm Trợ lý AI → gõ "vừa mua đồ ăn sáng hết 20k" → Giao dịch đề xuất (Chi 20.000đ, "Ăn uống › Ăn sáng", "Tiền mặt", Quỹ "Chi tiêu nhà", hôm nay 7:40) → Xác nhận. Tối chụp hoá đơn 12 món → đề xuất 1.284.000đ tách 3 Dòng tách → đổi Tài khoản tiền sang MoMo → xác nhận. Dòng nhỏ dưới ô nhắn: "Hộ còn 47/50 lượt hôm nay". Ngoại lệ: hết lượt → báo hết, mở form ghi tay, giới thiệu Gói cao hơn; mất mạng → báo cần mạng, mở form ghi tay.

## 4. Form-factor, nền tảng, giai đoạn

- **Công nghệ:** Flutter, Dart 3, Riverpod — một bộ mã cho Android, iOS, web. (addendum.md §1)
- **NFR-3:** Android, iOS, web (PWA) cùng bộ mã; app iOS từ P3. Tính năng giống nhau trừ: widget (chỉ app mobile), quảng cáo (chỉ app mobile), Sign in with Apple (chỉ iOS), giới hạn của bản web ở FR-21. (prd.md §6)
- **FR-21 Bản web:** dùng toàn bộ tính năng trên trình duyệt máy tính lẫn điện thoại, cài như PWA; chạy độc lập. Máy tính: bố cục tận dụng màn hình rộng — danh sách Giao dịch dạng bảng, lọc nhiều điều kiện. Điện thoại (kể cả Safari iPhone) từ P1: bố cục một cột, ghi nhanh từ Mẫu cùng mục tiêu thao tác như Android. Không quảng cáo trên web. (prd.md FR-21)
- Không có bản desktop native. (prd.md §8)
- **P1 — Bản cho gia đình** (prd.md §9.1): Android + web (PWA); phát hành qua **kênh thử nghiệm Google Play**. Tính năng: FR-1…FR-8, FR-11 (lưu mã tiền tệ, chỉ VND), FR-12…FR-17, FR-20, FR-21, FR-23…FR-25, FR-30, FR-31, FR-36, FR-43…FR-45; CR-1, CR-2 (tối thiểu), CR-3, CR-10. Không giới hạn Gói, không quảng cáo. Cổng: SM-1.
- **P2 — Beta công khai** (prd.md §9.2): thêm FR-9, FR-10, FR-18, FR-19, FR-22 (Android), FR-26, FR-28, FR-29, FR-32, FR-47, FR-48, FR-49; tiếng Anh hoàn chỉnh; CR-2, CR-5…CR-8. Chưa bán Gói, chưa quảng cáo, chưa giới hạn. Cổng: SM-2, SM-3, không lỗi mất dữ liệu.
- **P3 — Ra mắt thương mại** (prd.md §9.3): app iOS (Sign in with Apple, widget iOS); FR-27, FR-33, FR-34, FR-35, FR-11 (ngoại tệ), FR-48 (`app-ads.txt`); Trợ lý AI FR-37…FR-42, FR-46; CR-4, CR-8, CR-9; Gói AI Ultra Plus; bật 4 giới hạn Gói Miễn phí. Có thể chia 2 đợt: (1) iOS, Premium, giới hạn, quảng cáo; (2) Trợ lý AI, AI Ultra Plus. `[ASSUMPTION]` Hộ beta vượt giới hạn: tặng Premium 3 tháng (chờ Q5).
- **Backlog** (prd.md §9.4): đọc thông báo biến động số dư Android (F10), đồng bộ ngân hàng Casso/SePay (F13); nguyên tắc: giao dịch tự động phải vào **hàng chờ** để xác nhận.

## 5. Tính năng → bề mặt có khả năng [SUY LUẬN cho cột "bề mặt"]

### P1
| Tính năng (nguồn) | Bề mặt [SUY LUẬN] |
|---|---|
| Đăng nhập Google/email (FR-1) | Màn đăng nhập/đăng ký |
| Đồng ý xử lý dữ liệu (CR-1) | Màn đồng ý lần đầu |
| Đăng xuất có cảnh báo Giao dịch chưa đồng bộ, nêu số lượng, chọn "đồng bộ xong rồi đăng xuất" hoặc huỷ (FR-1) | Hộp thoại đăng xuất |
| Khoá app PIN/vân tay/Face ID, thời gian khoá lại; quên PIN → đăng nhập lại (FR-2) | Màn khoá/nhập PIN; cài đặt bảo mật |
| Tạo Hộ, chọn ngày bắt đầu Kỳ, Tiền chính (FR-3); chuyển giữa nhiều Hộ `[ASSUMPTION]` | Luồng tạo Hộ; bộ chọn Hộ |
| Mời Thành viên (link/mã, Vai trò, hết hạn 7 ngày, thu hồi) (FR-4) | Màn Thành viên / tạo Lời mời; màn chấp nhận Lời mời |
| Đổi Vai trò, xoá, chuyển quyền Chủ hộ, rời Hộ (FR-6) | Chi tiết Thành viên; cài đặt Hộ |
| Tài khoản tiền: tạo/sửa/ẩn, loại tiền mặt/ngân hàng/ví/thẻ tín dụng, số dư ban đầu (FR-7) | Danh sách & form Tài khoản tiền |
| Điều chỉnh số dư → Giao dịch điều chỉnh (FR-8) | Hành động trên chi tiết Tài khoản tiền |
| Danh mục hai cấp, tạo/sửa/ẩn/sắp xếp (FR-12) | Quản lý Danh mục |
| Quỹ chung/Quỹ riêng, lưu trữ (FR-13) | Danh sách & form Quỹ |
| Ghi Giao dịch Thu/Chi/Chuyển khoản nội bộ, ghi chú, Tag; xoá mềm 30 ngày (FR-14) | Form ghi Giao dịch; danh sách/sổ; thùng rác/khôi phục |
| Lịch sử sửa (FR-15) | Màn lịch sử phiên bản của Giao dịch |
| Mẫu giao dịch, ô số tiền tính `+ − × ÷`, ≤3 thao tác (FR-16) | Ghi nhanh từ Mẫu; quản lý Mẫu |
| Giao dịch định kỳ, sửa/bỏ qua một lần (FR-17) | Danh sách & form định kỳ |
| Dấu "chờ đồng bộ" (FR-20) | Chỉ báo trạng thái trên từng Giao dịch |
| Kỳ tuỳ chỉnh 1–28 (FR-23) | Cài đặt Hộ |
| Báo cáo Thu/Chi/chênh lệch theo Kỳ, Danh mục, Quỹ, Tài khoản tiền, Người tạo (FR-24) | Màn báo cáo |
| Tìm theo ghi chú, lọc đa điều kiện, tổng Thu/Chi kết quả, xem dạng lịch, sáng/tối (FR-25) | Tìm kiếm/lọc; chế độ lịch; cài đặt giao diện |
| Nhập Money Manager: xem trước, đếm dòng hợp lệ, dòng lỗi + lý do, ánh xạ/tạo mới (FR-30) | Wizard nhập dữ liệu |
| Xuất CSV/JSON; xoá tài khoản (Cài đặt → Tài khoản, ≤3 chạm từ màn hình chính; link web công khai; xác nhận hai bước; chọn Chủ hộ mới; nhắc huỷ gói ở store) (FR-31, CR-10) | Màn xuất; luồng xoá tài khoản (app + trang web công khai) |
| Màn bắt buộc cập nhật khi dưới phiên bản tối thiểu (FR-36) | Màn chặn cập nhật |
| Chọn Ngôn ngữ giao diện (FR-43) | Cài đặt ngôn ngữ |

### P2
| Tính năng | Bề mặt [SUY LUẬN] |
|---|---|
| Thẻ tín dụng: ngày sao kê, hạn thanh toán, trả góp; dư nợ & số phải trả (FR-9) | Chi tiết thẻ tín dụng |
| Khoản vay, tiết kiệm, cho mượn/đi mượn; biểu đồ tài sản ròng mỗi Kỳ (FR-10) | Loại Tài khoản tiền mới; biểu đồ tài sản ròng |
| Tách Giao dịch thành Dòng tách, không lưu nếu lệch tổng (FR-18) | Trình chỉnh Dòng tách trong form |
| Ảnh hoá đơn đính kèm (FR-19) | Đính kèm/xem ảnh |
| Widget Android: ghi nhanh + tổng Kỳ (FR-22) | Widget màn hình chính |
| Ngân sách theo Danh mục mỗi Kỳ, biểu đồ so thực chi (FR-26) | Màn Ngân sách |
| Thông báo nhắc định kỳ (FR-28), cảnh báo Ngân sách 80%/100% (FR-29) | Thông báo đẩy; cài đặt thông báo |
| Luồng làm quen: tạo Hộ/nhập Lời mời → (tuỳ chọn) nhập MM → Tài khoản tiền đầu → Giao dịch đầu → mời (FR-32) | Onboarding nhiều bước, bỏ qua được |
| Thành viên trẻ em + xác nhận đồng ý cha mẹ; nhắc rà soát Hộ P1 (FR-47) | Tuỳ chọn trong tạo Lời mời / cài đặt Hộ |
| Website công khai: giới thiệu, chính sách, điều khoản, link bản web, Việt + Anh (FR-48) | Website marketing |
| Khôi phục Hộ mới từ file JSON, xem trước như FR-30 (FR-49) | Wizard khôi phục |

### P3
| Tính năng | Bề mặt [SUY LUẬN] |
|---|---|
| Sign in with Apple, app iOS, widget iOS (FR-1, FR-22) | — |
| Đa tiền tệ, sửa tỷ giá từng Giao dịch (FR-11) | Chọn tiền tệ trong Tài khoản tiền/Giao dịch |
| Báo cáo nâng cao: xu hướng nhiều Kỳ, so sánh Kỳ, xuất PDF/Excel; Ngân sách nâng cao (FR-27) | Màn báo cáo nâng cao |
| Mua/chuyển/nâng/hạ Gói, cảnh báo nếu Hộ đã có Gói, hiển thị Gói/người mua/hạn (FR-33) | Paywall / màn Gói; cài đặt Hộ |
| Hộ mất Gói: Chủ hộ chọn Người ghi giữ quyền ghi, báo trước 7 ngày (FR-34) | Màn chọn người giữ quyền ghi; banner sắp hết hạn |
| Quảng cáo banner/toàn màn hình (FR-35) | Vị trí quảng cáo |
| Trợ lý AI: chat nhắn/ảnh, thẻ đề xuất sửa được, Xác nhận/Bỏ, số lượt còn lại, hết lượt (FR-37…FR-41, FR-46) | Khung trò chuyện AI; thẻ Giao dịch đề xuất |
| Đồng ý riêng cho AI, bật/tắt cá nhân & cả Hộ (FR-42) | Màn đồng ý AI; cài đặt AI |

## 6. Dữ liệu & khái niệm domain (prd.md §3 trừ khi ghi khác)

- **Người dùng** (có thể thuộc nhiều Hộ `[ASSUMPTION]`); **Hộ** (sổ chung khép kín, 1 Chủ hộ, một Gói); **Thành viên**; **Vai trò**: Chủ hộ / Người ghi / Người xem; **Người ghi tạm khoá**; **Thành viên được ghi**; **Thành viên trẻ em** (<16 `[ASSUMPTION]`, Q12); **Người tạo**; **Lời mời**.
- **Tài khoản tiền** (tiền mặt, ngân hàng, ví điện tử, thẻ tín dụng, khoản vay, tiết kiệm, cho mượn/đi mượn) — *khác với tài khoản đăng nhập* (PRD nhấn mạnh). **Số dư** luôn tính, không nhập tay.
- **Quỹ** — nhãn phân bổ theo mục đích, độc lập với Tài khoản tiền (phân bổ ảo `[ASSUMPTION]`): **Quỹ chung**, **Quỹ riêng**.
- **Danh mục** (Thu/Chi, hai cấp). **Giao dịch**: Thu, Chi, **Chuyển khoản nội bộ** (một bản ghi, không tính Thu/Chi). **Giao dịch điều chỉnh**, **Dòng tách**, **Giao dịch định kỳ**, **Mẫu giao dịch**, **Tag**, **Kỳ**, **Ngân sách**, **Ngân sách nâng cao**, **Lịch sử sửa**.
- **Gói**: Miễn phí / Premium / AI Ultra Plus; **Gói trả phí** đi theo **người mua Gói**; **Hộ beta**; **Trợ lý AI**, **Giao dịch đề xuất** (chưa nằm trong sổ cho tới khi xác nhận), **Lượt AI**; **Tiền chính của Hộ** (mặc định VND); **Ngôn ngữ giao diện** (thuộc Người dùng, không thuộc Hộ).
- PRD yêu cầu "Thuật ngữ ở §3 được dùng đúng nguyên văn trong toàn bộ tài liệu." (prd.md §0)

**Quy tắc ảnh hưởng UI:**
- Ma trận quyền FR-5 (Đọc sổ / Ghi / Quản lý Tài khoản tiền-Quỹ chung-Danh mục / Quỹ riêng / Mời-xoá / Mua Gói) cho 4 trạng thái: Chủ hộ, Người ghi, Người ghi tạm khoá, Người xem. Thực thi cả UI lẫn máy chủ. (FR-5)
- **Riêng tư Quỹ riêng:** tên, số dư, danh sách Giao dịch chỉ chủ Quỹ và Chủ hộ thấy; người khác thấy "Quỹ riêng" không tên; báo cáo gộp một dòng "Quỹ riêng"; áp cho Lịch sử sửa, báo cáo, tìm kiếm/lọc, file xuất, dữ liệu AI, thông báo đẩy. (FR-13, FR-15, FR-24, FR-25; addendum.md §4) `[NOTE FOR PM]`: Chủ hộ xem được Quỹ riêng của mọi người kể cả vợ/chồng — "cần chủ sản phẩm xác nhận trước khi sang UX".
- Chuyển khoản nội bộ không bao giờ trong tổng Thu/Chi. (FR-14, FR-24)
- Ẩn Tài khoản tiền/Danh mục, lưu trữ Quỹ không xoá Giao dịch; Danh mục ẩn không hiện khi ghi mới nhưng vẫn hiện ở Giao dịch cũ. (FR-7, FR-12, FR-13)
- Giao dịch điều chỉnh đánh dấu riêng, loại được khỏi báo cáo. (FR-8)
- Xung đột offline: bản muộn hơn thắng theo cả Giao dịch; xoá thắng sửa; bản thua nằm trong Lịch sử sửa. (FR-15)
- Giao dịch của người đã rời vẫn hiện tên Người tạo; người xoá tài khoản → "Thành viên cũ". (FR-6, FR-31)
- Đổi ngày bắt đầu Kỳ → báo cáo Kỳ cũ tính lại; Ngân sách áp từ Kỳ kế. (FR-23)
- Ngân sách Kỳ trước sao làm mặc định Kỳ mới. (FR-26)
- Dòng tách: tổng phải bằng số tiền, không cho lưu nếu lệch. (FR-18)
- Giới hạn Gói Miễn phí (từ P3): 2 Thành viên được ghi + 1 Người xem = tối đa 3; Lời mời đang chờ chiếm chỗ; Quỹ chung giới hạn (số Q3); ảnh giới hạn; 5 Lượt AI/ngày. Chặn → "giới thiệu Gói trả phí". (§5, FR-4, FR-13, FR-19, FR-40)
- Quỹ chung vượt giới hạn khi về Miễn phí → chỉ đọc (không gắn Giao dịch mới). (FR-13)
- Gói áp trong vòng 1 phút cho mọi Thành viên mọi thiết bị; mọi Thành viên thấy Gói, người mua, ngày hết hạn. (FR-33)
- Lượt AI tính theo Hộ, đặt lại 00:00 giờ VN; Giao dịch đề xuất chưa xử lý tự huỷ lúc 00:00. (FR-39, FR-40, NFR-12)
- Thành viên trẻ em: không quảng cáo, không Trợ lý AI, không làm Chủ hộ. (FR-47)
- Số tiền lưu đơn vị nhỏ nhất kèm mã tiền tệ từ P1; UI P1–P2 chỉ VND. (FR-11; addendum.md §3)
- Giao dịch có `source` (thêm giá trị `ai`), `confirmed_by`; nguồn "Trợ lý AI" được đánh dấu. (FR-39; addendum.md §8)
- Trạng thái đồng bộ (sealed class): chờ, đã đồng bộ, lỗi. (addendum.md §2) — lưu ý PRD chỉ mô tả dấu "chờ đồng bộ"; trạng thái "lỗi" chưa có hành vi UI.

## 7. Ràng buộc UX

- **Accessibility (NFR-11 `[ASSUMPTION]`):** hỗ trợ cỡ chữ hệ thống và trình đọc màn hình ở luồng ghi Giao dịch và xem báo cáo; cỡ chữ tới 200% không vỡ luồng ghi.
- **i18n (FR-43…FR-46, §4.14; addendum.md §9):** Việt + Anh, theo từng Người dùng; mặc định theo ngôn ngữ thiết bị; P1 tiếng Việt hoàn chỉnh (tiếng Anh có thể thiếu, chỗ thiếu hiện tiếng Việt); từ P2 đủ hai ngôn ngữ, không phát hành màn hình một ngôn ngữ; đổi có hiệu lực ngay, đồng bộ mọi thiết bị; mọi chữ app tạo (lỗi, đẩy, email, onboarding, đồng ý, file xuất) theo ngôn ngữ chọn; dữ liệu người dùng không tự dịch (FR-44); giao diện chịu chữ dài hơn ~40% `[ASSUMPTION]`; không RTL, không ngôn ngữ thứ ba (Q11). Không có chuỗi viết cứng (ARB).
- **Tiền tệ/định dạng (FR-45):** `20.000 ₫`, `24/11/2026` (vi); `₫20,000`, `Nov 24, 2026` (en); ngày đầu tuần theo ngôn ngữ; ô nhập hiểu dấu phân cách theo ngôn ngữ — với VND cả `.` và `,` là phân cách nghìn; **ô nhập luôn hiện số tiền đã hiểu trước khi lưu** `[ASSUMPTION]`. Ô số tiền tính `+ − × ÷` (FR-16). AI hiểu "20k", "1tr2", "500 cành", "$5", "1.2m" (FR-37; addendum.md §8–9).
- **Thời gian (NFR-12):** lưu UTC, hiển thị theo múi giờ thiết bị; mốc hệ thống theo giờ VN.
- **Offline/sync:** NFR-1 mọi thao tác xem/tạo/sửa Giao dịch offline; NFR-2 ≤ 5 giây ở 95%; FR-20 dấu chờ đồng bộ nhìn thấy được; bản web ghi offline sau lần mở đầu có mạng; Safari có thể xoá dữ liệu sau 7 ngày không mở trừ khi đã "Thêm vào màn hình chính" → onboarding iPhone nên hướng dẫn "Thêm vào màn hình chính", app nên cảnh báo khi còn Giao dịch chưa đồng bộ lâu (addendum.md §10). Trợ lý AI không chạy offline → mở form ghi tay (§4.13; addendum.md §8). Đăng xuất không bao giờ âm thầm xoá thay đổi chưa đồng bộ (FR-1).
- **Bảo mật/riêng tư:** khoá app PIN/sinh trắc; khi khoá bật, không hiện nội dung tài chính ở màn đa nhiệm (FR-2); widget không hiện số tiền khi khoá bật (FR-22); thông báo Ngân sách không hiện số tiền trên màn hình khoá khi khoá bật (FR-29); web: PIN, sinh trắc qua WebAuthn khi trình duyệt hỗ trợ (addendum.md §10); riêng tư Quỹ riêng (FR-13); đồng ý CR-1, đồng ý AI riêng CR-9/FR-42 (giải thích dữ liệu gửi đi); xoá tài khoản xác nhận hai bước, nêu dữ liệu giữ lại và thời hạn trên màn xác nhận (FR-31); quảng cáo không cá nhân hoá (CR-4); analytics không chứa số tiền/ghi chú/tên (NFR-8).
- **Thông báo (P2):** nhắc định kỳ trước 1 ngày, tắt được (FR-28); cảnh báo Ngân sách 80%/100% cho Chủ hộ & Người ghi, tắt được (FR-29); trên iPhone web chỉ nhận khi đã thêm vào màn hình chính (iOS 16.4+) và cho phép (addendum.md §10).
- **Dark mode:** "chọn giao diện sáng/tối" (FR-25).
- **Performance:** ghi từ Mẫu ≤ 3 thao tác từ lúc mở app (đã mở khoá) (FR-16, áp cả web điện thoại từ P1); SM-6 trung vị mở form→lưu ≤ 10 giây; AI ≤ 5 s tin nhắn, ≤ 10 s ảnh ở 90% `[ASSUMPTION]`; Gói áp trong ≤ 1 phút (FR-33); xoá tài khoản ≤ 3 chạm từ màn hình chính (FR-31).
- **Input modalities:** chạm/form; bàn phím số mở sẵn ở ô số tiền (addendum.md §10); câu nhắn tự nhiên + chụp/chọn ảnh (FR-37, FR-38); **không** giọng nói (ngoài phạm vi, §4.13); máy tính: bảng + lọc đa điều kiện (FR-21); widget (FR-22).
- **Quảng cáo (P3, FR-35):** không chắn luồng ghi (mở form tới lưu xong); banner; toàn màn hình chỉ ở điểm chuyển màn hình ngoài luồng ghi `[ASSUMPTION]`; không trên web, không khi có Gói trả phí, không cho Thành viên trẻ em; vị trí/tần suất chỉnh từ xa.
- **Cấu hình từ xa (FR-36):** cờ tính năng, giới hạn Gói, tần suất quảng cáo, phiên bản tối thiểu → UI phải chịu được giá trị thay đổi [SUY LUẬN].

## 8. Thương hiệu / giọng điệu / cảm xúc

- Tên "OurMoney" là **tên tạm** (Q1). (prd.md tiêu đề, §12)
- "Ghi chép phải nhẹ như nhắn tin." (prd.md §1); nguyên tắc 5 "**Đơn giản.** Ghi chép nhẹ như nhắn tin; tính năng làm luồng ghi dài hơn phải chứng minh được giá trị." (§1.1)
- Cảm xúc mục tiêu: "yên tâm rằng sổ đúng; không bị quảng cáo làm phiền lúc đang ghi." (§2.1)
- Xã hội: "vợ chồng cùng nhìn một con số, không phải hỏi nhau 'khoản này anh ghi chưa?'". (§2.1)
- Phản ứng với đối thủ: app gốc bị chê "khó làm quen, không có hướng dẫn" (§4.10); "sao lưu và khôi phục khó hiểu" (FR-49); Money Manager "thu phí đồng bộ mà vẫn bị chê" → đồng bộ luôn miễn phí (§1.1).
- Thông điệp giá trị Premium: "bỏ quảng cáo" và "mở rộng Hộ" (§5). Quảng cáo "vừa phải"; không đánh đổi trải nghiệm ghi chép (§8, SM-C1).
- Chuỗi UI nguyên văn có trong nguồn: "chờ đồng bộ", "Quỹ riêng", "Thành viên cũ", "Hộ còn 47/50 lượt hôm nay", "Xác nhận", "Bỏ", nguồn "Trợ lý AI", "Ăn uống › Ăn sáng".
- Không có màu, font, logo hay brand guideline nào trong nguồn.

## 9. Quyết định UI/visual đã nêu rõ

- Máy tính: danh sách Giao dịch **dạng bảng**, lọc nhiều điều kiện cùng lúc. (FR-21)
- Điện thoại web: **bố cục một cột** vừa màn hình. (FR-21) Ghi nhanh: "bố cục một cột, nút ghi trong tầm ngón cái, bàn phím số mở sẵn ở ô số tiền." (addendum.md §10)
- Giao dịch chưa đồng bộ có **dấu hiệu nhìn thấy được**, biến mất khi đồng bộ. (FR-20, UJ-2)
- Giao dịch đề xuất của AI hiện **dạng thẻ** đủ trường, sửa ngay trên thẻ, hai lựa chọn **Xác nhận** / **Bỏ**; nhiều đề xuất → xác nhận từng cái hoặc tất cả; trường tự suy ra **được đánh dấu**. (FR-37, FR-39)
- Số Lượt AI còn lại **luôn hiện** trong khung trò chuyện (dòng nhỏ dưới ô nhắn, UJ-6). (FR-40)
- Hết lượt AI → mở form ghi tay, đưa nguyên văn câu vừa nhắn vào ô ghi chú. (FR-40)
- Xoá tài khoản: Cài đặt → Tài khoản, ≤ 3 chạm; xác nhận hai bước. (FR-31)
- Nhập/khôi phục: bản xem trước, số dòng hợp lệ, từng dòng lỗi với lý do. (FR-30, FR-49)
- Biểu đồ: Ngân sách so với thực chi (FR-26); tài sản ròng một điểm mỗi Kỳ (FR-10).
- Xem dạng lịch; chế độ sáng/tối. (FR-25)
- Danh sách kết quả lọc hiện tổng Thu và tổng Chi. (FR-25)
- Màn bắt buộc cập nhật, không cho ghi tiếp. (FR-36)
- Quảng cáo: banner; toàn màn hình chỉ ngoài luồng ghi. (FR-35)
- Widget: Người xem/Người ghi tạm khoá không thấy nút ghi; không hiện số tiền khi khoá bật. (FR-22)
- Danh mục mặc định có ví dụ dạng "Ăn uống › Ăn sáng" (cha › con). (UJ-6)

## 10. Câu hỏi mở / giả định / khoảng trống UX

Câu hỏi mở chính thức (prd.md §12) liên quan UX:
- **Q1** tên app & tên miền (ảnh hưởng thương hiệu).
- **Q2** giá Gói, dùng thử miễn phí? (paywall).
- **Q3** số Quỹ chung và dung lượng ảnh Gói Miễn phí.
- **Q4** nội dung Premium/AI Ultra Plus, Báo cáo/Ngân sách nâng cao thuộc Gói nào.
- **Q5** xử lý Hộ beta vượt giới hạn khi ra P3.
- **Q9** AI có trả lời câu hỏi chi tiêu không.
- **Q10** ngưỡng sử dụng hợp lý AI Ultra Plus, "tạm chậm lại" là gì.
- **Q11** ngôn ngữ thứ ba.
- **Q12** ngưỡng tuổi trẻ em, hình thức đồng ý cha mẹ.
- **Q7** thời hạn xoá dữ liệu (cần hiện trên màn xác nhận xoá).
- `[NOTE FOR PM]` FR-13: Chủ hộ thấy Quỹ riêng của mọi người — **cần chủ sản phẩm xác nhận trước khi sang UX**.

Giả định đáng kể cho UX: tên/hoàn cảnh nhân vật là minh hoạ; nhiều Hộ & chuyển Hộ (FR-3); Lời mời 7 ngày (FR-4); xoá mềm 30 ngày (FR-14); ≤3 thao tác (FR-16); 200% cỡ chữ (NFR-11); chữ dài hơn 40%; quảng cáo toàn màn hình ngoài luồng ghi; widget theo quyền.

Khoảng trống [SUY LUẬN] — nguồn chưa nói:
- Cấu trúc điều hướng / màn hình chính (home) là gì; "màn hình chính" được nhắc (FR-31, ≤3 chạm) nhưng không định nghĩa nội dung.
- Không có hướng dẫn hình ảnh: màu, font, icon, brand, cách biểu diễn Thu/Chi/Chuyển khoản, cách thể hiện số âm.
- Hành vi UI cho trạng thái đồng bộ "lỗi" (addendum §2 có, PRD không mô tả).
- Cảnh báo "Giao dịch chưa đồng bộ lâu" trên iPhone web: ngưỡng thời gian và cách hiện chưa xác định.
- Cách hiện trạng thái Người ghi tạm khoá, Quỹ chung chỉ đọc, Hộ vượt giới hạn cho từng Vai trò.
- Cách "giới thiệu Gói trả phí" khi chạm giới hạn (mức độ chen ngang, tần suất) — chỉ biết không chắn luồng ghi với quảng cáo.
- Chuyển giữa nhiều Hộ: vị trí và cách thể hiện.
- Onboarding chỉ có ở P2 (FR-32); P1 vào app thế nào (UJ-1 mô tả chuỗi bước nhưng FR-32 thuộc P2).
- Thể hiện xung đột sửa trong Lịch sử sửa (UJ-2) — có báo người dùng không, hay chỉ nằm trong lịch sử.
- Báo cáo: loại biểu đồ cụ thể (chỉ biết Ngân sách vs thực chi, tài sản ròng).
- Giao diện xem dạng lịch (FR-25) chưa mô tả.
- Dark mode: chỉ biết "chọn sáng/tối" — có theo hệ thống không chưa rõ.
- Mục tiêu responsive ngoài hai cực (điện thoại một cột, máy tính bảng dữ liệu) — tablet chưa nói.
- Trạng thái rỗng, lỗi, tải chưa mô tả.
- Nội dung trang xoá tài khoản công khai trên web (không cần cài app) và website FR-48 chưa có cấu trúc.

## 11. Non-goals ảnh hưởng UX (prd.md §8, §2.2, §4.13, §4.14)

- Không phải app kế toán doanh nghiệp/hộ kinh doanh; không đầu tư, chứng khoán, tiền số.
- Không giữ tiền, không chuyển tiền thật, không kết nối thanh toán — "chỉ ghi sổ".
- Không đọc thông báo ngân hàng, không đồng bộ ngân hàng trong P1–P3 (backlog).
- Không mã hoá đầu cuối; **không có bản desktop native** (máy tính dùng web).
- Trợ lý AI không tự ghi khi chưa xác nhận; không tư vấn tài chính; không trả lời ngoài chủ đề ghi Giao dịch; không hỏi đáp chi tiêu (Q9); không giọng nói.
- Không lấy quảng cáo làm nguồn thu chính; không đánh đổi trải nghiệm ghi chép để tăng quảng cáo (SM-C1).
- Không bán gói trọn đời (§5).
- Không RTL, không ngôn ngữ thứ ba trong bản đầu.
- Không giới hạn đồng bộ theo Gói (nguyên tắc 4, §1.1).
- Người dùng không phải tự sao lưu (NFR-9, FR-49).
