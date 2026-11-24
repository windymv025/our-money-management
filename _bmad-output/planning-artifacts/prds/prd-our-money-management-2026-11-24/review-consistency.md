# Review tính nhất quán nội bộ — PRD OurMoney

- **Đối tượng:** `prd.md` (626 dòng) + `addendum.md`, đối chiếu `.memlog.md` (mục sau thay mục trước).
- **Ngày:** 2026-11-24
- **Phạm vi:** quy tắc Gói, gắn giai đoạn, tham chiếu chéo, thuật ngữ, chỉ mục giả định §13, khả năng kiểm thử.
- **Số dòng** trích theo `prd.md` hiện tại (đánh số từ 1, tính cả dòng trống).

## Kết luận

Các quy tắc Gói cốt lõi (Miễn phí tối đa 3 Thành viên = Chủ hộ + 1 Người ghi + 1 Người xem, Lời mời đang chờ chiếm chỗ, 5/50/không giới hạn Lượt AI, đa tiền tệ Miễn phí, Lượt AI tính theo Hộ) được ghi **khớp nhau** ở UJ-4, §3, FR-4, FR-40, §5, §9.3. Đánh số FR/NFR/CR/SM/UJ/Q liên tục, không có tham chiếu treo tới câu hỏi đã xoá. Phần lệch còn lại do sửa nhiều lần: (1) quy tắc song ngữ mâu thuẫn với lộ trình P1, (2) trạng thái "Người ghi tạm chỉ xem" khi hết hạn chưa được định nghĩa, (3) Hộ beta ở §9.3 trả lời trước câu hỏi Q5, (4) chữ "Premium" vẫn dùng ở chỗ phải là "Gói trả phí", (5) §13 lệch với các thẻ `[ASSUMPTION]` trong thân bài.

| Mức | Số lượng |
| --- | --- |
| Critical | 0 |
| High | 5 |
| Medium | 15 |
| Low | 14 |

---

## HIGH

### H1. Quy tắc "mọi tính năng phải đủ hai ngôn ngữ" mâu thuẫn với P1 chỉ có tiếng Việt hoàn chỉnh
- **Vị trí:** §4.14 NFR riêng, dòng 441 ("Tính năng nào ra mắt cũng phải có đủ cả hai ngôn ngữ; không phát hành màn hình chỉ có một ngôn ngữ") ↔ §9.1 dòng 518 ("tiếng Việt hoàn chỉnh") ↔ §9.2 dòng 522 ("tiếng Anh hoàn chỉnh cho mọi màn hình", `[ASSUMPTION]`) ↔ Q12 dòng 584. Liên quan FR-43 dòng 419 (P1): máy có ngôn ngữ chưa hỗ trợ thì mặc định là **tiếng Anh**, dù ở P1 bản tiếng Anh chưa hoàn chỉnh.
- **Mâu thuẫn:** Nếu áp NFR dòng 441 thì P1 không phát hành được. FR-43 không nói rõ ở P1 có cho chọn tiếng Anh hay không, nên tester không biết cái gì đạt.
- **Sửa:** Đổi dòng 441 thành "Từ P2 (beta công khai), tính năng nào ra mắt cũng phải có đủ cả hai ngôn ngữ." Thêm vào FR-43 một gạch đầu dòng: "P1: khung đa ngôn ngữ và tiếng Việt hoàn chỉnh; lựa chọn tiếng Anh ẩn/đánh dấu thử nghiệm; ngôn ngữ chưa hỗ trợ mặc định tiếng Việt cho tới P2." `[ASSUMPTION]`

### H2. §9.3 đã chốt quyền của Hộ beta trong khi Q5 còn mở
- **Vị trí:** §9.3 dòng 528 ("Hộ beta đang vượt giới hạn Thành viên được giữ nguyên Thành viên **và quyền**; xem Q5 về ưu đãi") ↔ Q5 dòng 577 ("tặng Premium một thời gian, hay giữ quyền vĩnh viễn?") ↔ FR-34 dòng 340–343.
- **Mâu thuẫn:** Câu ở §9.3 không gắn thẻ nhưng đọc như đã quyết là "giữ nguyên quyền" (mọi Người ghi vẫn được ghi), trong khi Q5 còn mở. Nếu là "tặng Premium có thời hạn" thì khi hết thời hạn phải chạy logic FR-34 (chọn 1 Người ghi). Câu này cũng không nói gì về Quỹ chung vượt giới hạn của Hộ beta.
- **Sửa:** Viết lại dòng 528: "Hộ beta vượt giới hạn Gói Miễn phí (Thành viên, Quỹ chung) được xử lý theo Q5; trong lúc chờ chốt, mặc định tặng Premium N tháng rồi áp FR-34. `[ASSUMPTION]`" Thêm mục tương ứng vào §13.

### H3. CR-8 (dữ liệu trẻ em) ở P3 nhưng con là Người xem từ P1 và thấy quảng cáo từ P2; không có FR nào xác định "trẻ em"
- **Vị trí:** CR-8 dòng 497 (hạn P3) ↔ §1 dòng 23, UJ-4 dòng 78–80 (con là Người xem) ↔ FR-35 dòng 346 và §9.2 dòng 522 (quảng cáo từ P2) ↔ CR-6/CR-7 "trước beta công khai (P2)".
- **Mâu thuẫn:** Beta công khai ở P2 đã cho trẻ em vào Hộ và hiện quảng cáo, nhưng chưa có đồng ý của cha mẹ và chưa tắt quảng cáo cho trẻ. Ngoài ra không có FR nào thu tuổi hoặc đánh dấu "Thành viên trẻ em", nên CR-8 không kiểm thử được.
- **Sửa:** Chuyển CR-8 sang "Trước beta công khai (P2)". Thêm vào FR-4/FR-6 một tiêu chí: "Khi tạo Lời mời, Chủ hộ đánh dấu được Thành viên dưới 16 tuổi `[ASSUMPTION: ngưỡng tuổi — cần pháp lý]`; Thành viên được đánh dấu không thấy quảng cáo (FR-35)". Thêm câu hỏi về ngưỡng tuổi vào §12.

### H4. FR-1: đăng xuất xoá dữ liệu trên máy, mâu thuẫn với cam kết không mất dữ liệu offline
- **Vị trí:** FR-1 dòng 139 ("Đăng xuất xoá dữ liệu Hộ đã lưu trên thiết bị đó") ↔ NFR-1 dòng 471 ("không mất dữ liệu đã ghi"), FR-20 dòng 256–257, cổng P2 dòng 524 ("không có lỗi mất dữ liệu nào chưa xử lý"), SM-5.
- **Mâu thuẫn:** Đăng xuất khi còn Giao dịch chưa đồng bộ sẽ xoá mất chúng.
- **Sửa:** Thêm vào FR-1: "Nếu còn Giao dịch chưa đồng bộ, app cảnh báo và chỉ xoá sau khi đồng bộ xong hoặc người dùng xác nhận bỏ (liệt kê số Giao dịch sẽ mất)."

### H5. Trạng thái "Người ghi tạm chỉ được xem" khi hết hạn chưa được định nghĩa, trái với FR-4/FR-5/§3
- **Vị trí:** FR-34 dòng 341–342; UJ-4 dòng 83 ↔ §3 dòng 102 ("Vai trò... một trong ba") ↔ FR-4 dòng 158 ("Ở Gói Miễn phí, Hộ có tối đa 1 Người ghi") ↔ bảng FR-5 dòng 165–169.
- **Mâu thuẫn:**
  1. Sau khi hết hạn, Hộ Miễn phí có nhiều "Người ghi" (một số bị tạm khoá), trái với câu "tối đa 1 Người ghi" của FR-4. Bảng quyền FR-5 không có trạng thái này. Chưa rõ Người ghi bị khoá có đổi Vai trò thành Người xem không, và có chiếm chỗ Người xem không.
  2. "Khi chưa chọn, Người ghi vào Hộ sớm nhất giữ quyền ghi" là suy luận mới, không có trong memlog, và không gắn thẻ.
  3. Không nói Chủ hộ chọn lúc nào (trước ngày hết hạn? có hạn chót không?), có đổi lựa chọn sau đó được không, và khi Người ghi đang giữ quyền rời Hộ thì sao.
  4. "Hạn mức Lượt AI về mức Miễn phí ngay từ ngày hôm sau" (dòng 339) không có trong memlog và không gắn thẻ.
- **Sửa:** Thêm vào §3 thuật ngữ "**Người ghi tạm khoá** — Người ghi giữ Vai trò nhưng chỉ đọc khi Hộ vượt giới hạn Gói; không chiếm chỗ Người xem". Thêm một dòng vào bảng FR-5. Sửa FR-4 thành "tối đa 1 Người ghi **đang hoạt động**". Ở FR-34, nói rõ thời điểm và cách đổi lựa chọn, rồi gắn `[ASSUMPTION]` cho quy tắc mặc định và quy tắc Lượt AI, kèm mục §13.

---

## MEDIUM

### M1. Viết "Premium" ở chỗ ý nghĩa là "Gói trả phí" (Premium hoặc AI Ultra Plus)
- **Vị trí:** §4.2 dòng 148; FR-4 dòng 158, 160; FR-13 dòng 215, 217; FR-33 dòng 332, 333, 336; FR-35 dòng 350; §9.2 dòng 523; UJ-4 dòng 83. §13 dòng 605 viết "Gói trả phí" còn thân FR-33 dòng 336 viết "đã có Premium".
- **Mâu thuẫn:** Tester đọc đúng chữ sẽ không kiểm AI Ultra Plus (ví dụ "không có quảng cáo khi Hộ có Premium", "Ở Premium số Thành viên không giới hạn"). Quy tắc "AI Ultra Plus gồm mọi quyền lợi của Premium" chỉ nằm ở §3 dòng 123 và còn là `[ASSUMPTION]`.
- **Sửa:** Định nghĩa "**Gói trả phí** — Premium hoặc AI Ultra Plus" ở §3, rồi thay ở các dòng trên. Khi hết hạn: "Gói trả phí hết hạn".

### M2. Giới hạn Gói trong các FR thuộc P1/P2 không ghi là chỉ áp từ P3
- **Vị trí:** FR-4 dòng 158–159 (FR P1, còn trỏ tới FR-33 ở P3), FR-6 dòng 177, FR-13 dòng 215, FR-19 dòng 249 (P2) ↔ §9.1 dòng 518 ("Chưa áp giới hạn Gói"), §9.2 dòng 523, §9.3 dòng 527.
- **Mâu thuẫn:** Tester P1 sẽ kiểm việc chặn Lời mời thứ 4. §9.2 chỉ nói chưa áp giới hạn "Thành viên và Quỹ chung", còn danh sách "bật giới hạn" ở §9.3 bỏ sót dung lượng ảnh, nên không rõ giới hạn ảnh (FR-19) có áp ở P2 hay không.
- **Sửa:** Gắn "(áp dụng từ P3)" vào các gạch đầu dòng giới hạn ở FR-4/6/13/19. Ở §9.2 và §9.3, liệt kê đủ 4 giới hạn: Thành viên, Quỹ chung, dung lượng ảnh, Lượt AI.

### M3. Thiếu thẻ giai đoạn hoặc thẻ giai đoạn không khớp §9
- **Vị trí:** FR-34 dòng 338 (P3 theo §9.3, không có thẻ); FR-46 dòng 433 (P3 theo §9.3, nằm trong §4.14 không có thẻ); FR-43 dòng 418 (thuộc cả P1 lẫn P2, không ghi gì); FR-22 dòng 266 (P2 nhưng nói tới iOS, trong khi iOS ra ở P3); §0 dòng 15–18 không nói quy ước "FR không có thẻ = P1".
- **Sửa:** Thêm "— P3" cho FR-34 và FR-46. Thêm vào §0: "FR không gắn giai đoạn thuộc P1". Ở FR-22, ghi "iOS từ P3".

### M4. §13 lệch với các thẻ `[ASSUMPTION]` trong thân bài và với memlog
- **Mục trong §13 không có thẻ ở thân bài:** dòng 608 "FR-40 — Hạn mức đặt lại 00:00 giờ VN", trong khi FR-40 dòng 389 không gắn thẻ (memlog dòng 24 ghi đây là assumption). Dòng 605 viết "Gói trả phí" nhưng thân bài viết "Premium".
- **Giả định trong memlog/thân bài không có thẻ và không có trong §13:**
  - "1 tin nhắn hoặc 1 ảnh = 1 Lượt AI" (FR-40 dòng 390, §3 dòng 126; memlog dòng 24).
  - Đồng ý riêng cho nhà cung cấp AI (FR-42 dòng 402, CR-9; memlog dòng 24).
  - FR-15 Lịch sử sửa là tính năng mới (memlog dòng 15).
  - Ngôn ngữ theo từng Người dùng (§4.14 dòng 416, §3 dòng 128; memlog dòng 28).
  - Khung đa ngôn ngữ từ P1 (§9.1 dòng 518).
  - Trợ lý AI song ngữ (FR-46; memlog dòng 28).
  - Không áp giới hạn Gói ở P1 (§9.1 dòng 518).
  - Các mặc định ở FR-34 (xem H5).
- **Thẻ có ở thân bài nhưng thiếu trong §13:** §2.2 dòng 49, FR-3 dòng 153, FR-31 dòng 313 (thời hạn xoá, Q7).
- **Sửa:** Gắn thẻ hoặc chuyển thành quyết định đã xác nhận, rồi cập nhật §13 tương ứng. Nếu chủ sản phẩm đã chốt mốc 00:00 giờ VN thì xoá mục ở dòng 608.

### M5. Người ghi "không quản lý Quỹ" nhưng lại tạo được Quỹ riêng
- **Vị trí:** §3 dòng 104 ("không quản lý Tài khoản tiền, Quỹ hay Thành viên"), bảng FR-5 dòng 168 (cột "Quản lý ... Quỹ": Không) ↔ FR-13 dòng 214 (Người ghi tạo được Quỹ riêng).
- **Sửa:** Đổi cột/câu thành "Quỹ chung". Thêm cột "Tạo/sửa Quỹ riêng của mình": Chủ hộ Có, Người ghi Có, Người xem Không.

### M6. Quy tắc riêng tư của Quỹ riêng chưa áp cho báo cáo, bộ lọc và Lịch sử sửa
- **Vị trí:** FR-13 dòng 216 ↔ FR-24 dòng 277 (báo cáo theo Quỹ, mọi Thành viên), FR-25 dòng 281 (lọc theo Quỹ), FR-15 dòng 230 (mọi Thành viên xem Lịch sử sửa, sẽ lộ tên Quỹ riêng).
- **Sửa:** Thêm vào FR-24/25/15: "Quỹ riêng của người khác hiện là 'Quỹ riêng' gộp chung, không có tên, trừ với chủ Quỹ và Chủ hộ."

### M7. Chữ "người ghi" bị dùng cho hai khái niệm, và nhóm "người được ghi" có nhiều cách gọi
- **Vị trí:** "người ghi" viết thường với nghĩa **người tạo Giao dịch** (có thể là Chủ hộ): FR-6 dòng 179, FR-24 dòng 277, FR-25 dòng 281, FR-31 dòng 314. Viết hoa "Người ghi" là Vai trò editor. Nhóm Chủ hộ + Người ghi có nhiều tên gọi: "2 người được ghi" (dòng 148, 464, 527), "2 chỗ được ghi" (dòng 79), "2 người ghi + 1 người xem" (dòng 80, viết thường), "Thành viên được ghi" (dòng 451).
- **Sửa:** Dùng "người tạo Giao dịch" (đúng với FR-14 dòng 226) cho nghĩa thứ nhất. Thêm vào §3 thuật ngữ "**Thành viên được ghi** — Chủ hộ và Người ghi" rồi dùng thống nhất.

### M8. Cách đếm Lượt AI còn chỗ mơ hồ
- **Vị trí:** FR-40 dòng 390 ("câu hỏi lại của trợ lý ... không tính lượt"), FR-37 dòng 371, 373, FR-38 dòng 379, FR-40 dòng 392.
- **Mâu thuẫn:** Câu hỏi lại là do trợ lý gửi, nên vốn không phải "lượt gửi". Thứ cần quy định là **câu trả lời của người dùng** cho câu hỏi lại. Chưa rõ tin nhắn không phải thu/chi và ảnh không đọc được có bị tính lượt không. "Điền những gì người dùng vừa nhắn" vào form khi đã hết lượt, tức không có AI phân tích, thì điền vào trường nào?
- **Sửa:** Liệt kê rõ: "Không tính: câu trả lời cho câu hỏi lại của trợ lý; lỗi hệ thống. Có tính: tin nhắn ngoài chủ đề; ảnh không đọc được `[ASSUMPTION]`." Khi hết lượt: "đưa nguyên văn câu nhắn vào ô ghi chú".

### M9. FR-45: ô số tiền nhận cả hai kiểu dấu phân cách nên có thể hiểu sai số tiền
- **Vị trí:** FR-45 dòng 431.
- **Mâu thuẫn:** Gõ "1.000" có thể là một nghìn (cách viết vi) hoặc 1,0 (cách viết en). Hiểu sai số tiền là lỗi nghiêm trọng nhất (addendum §8 dòng 75). Tiêu chí hiện tại không kiểm thử được.
- **Sửa:** "Ô nhập hiểu dấu phân cách theo ngôn ngữ giao diện; với VND (không có phần thập phân), cả `.` và `,` đều là phân cách hàng nghìn; luôn hiện số đã hiểu trước khi lưu."

### M10. "Bản sửa sau cùng" không rõ tính theo mốc nào
- **Vị trí:** FR-15 dòng 231, UJ-2 dòng 70.
- **Sửa:** Ghi rõ "sau cùng theo thời điểm sửa trên thiết bị" hoặc "theo thứ tự tới máy chủ" `[ASSUMPTION]`, và cách xử lý khi đồng hồ thiết bị lệch.

### M11. FR-13 nói "lưu trữ bớt" Quỹ nhưng không có tính năng lưu trữ Quỹ; phạm vi "chỉ đọc" chưa rõ
- **Vị trí:** FR-13 dòng 217. FR-12 và FR-7 có "ẩn" cho Danh mục và Tài khoản tiền, nhưng FR-13 không có thao tác ẩn hay lưu trữ Quỹ.
- **Sửa:** Thêm vào FR-13: "Chủ hộ lưu trữ được Quỹ; Quỹ đã lưu trữ không tính vào giới hạn". Ghi rõ khi Quỹ chỉ đọc thì Giao dịch cũ có sửa được hay không.

### M12. FR-3 cho chọn Tiền chính ở P1 trong khi P1–P2 chỉ có VND; FR-11 không nói nguồn tỷ giá
- **Vị trí:** FR-3 dòng 151 ↔ FR-11 dòng 204, §9.1 dòng 518. FR-11 dòng 203 ("báo cáo quy đổi") không nói tỷ giá lấy từ đâu, lấy lúc nào, nhập tay hay tự động.
- **Sửa:** Ở FR-3, ghi "(P1–P2 cố định VND)". Ở FR-11, thêm tiêu chí về nguồn tỷ giá và thời điểm quy đổi (tỷ giá ngày giao dịch hay tỷ giá hiện tại), hoặc thêm câu hỏi vào §12.

### M13. UJ-3 nói "đóng Kỳ" nhưng không có FR nào cho việc này
- **Vị trí:** UJ-3 dòng 76. UJ-3 dòng 74 còn dùng Ngân sách (FR-26, P2), trong khi UJ-3 là hành trình của P1 (SM-1).
- **Sửa:** Bỏ "đóng Kỳ" (Kỳ tự chuyển theo ngày bắt đầu), hoặc thêm FR khoá Kỳ. Ghi chú bước Ngân sách là từ P2.

### M14. FR-27 và §5 nói "Ngân sách nâng cao" nhưng không định nghĩa
- **Vị trí:** FR-27 dòng 287, §5 dòng 467.
- **Sửa:** Liệt kê nội dung (ví dụ chuyển dư sang Kỳ sau, Ngân sách theo Quỹ, ...) hoặc đưa vào Q4.

### M15. "Hộ hoạt động" chưa được định nghĩa, nên các chỉ số không đo được
- **Vị trí:** SM-3 dòng 540, SM-4 dòng 541, SM-8 dòng 547, SM-C3 dòng 552. SM-C2 dòng 551 không có ngưỡng ("Nếu cao").
- **Sửa:** Định nghĩa trong §10 (ví dụ "Hộ có ≥ 1 Giao dịch trong 7 ngày qua"). Đặt ngưỡng cảnh báo cho SM-C2.

---

## LOW

- **L1.** Q4 dòng 576 viết trước khi có AI: phần "chỉ gồm bỏ quảng cáo + không giới hạn Thành viên + Quỹ chung" bỏ sót 50 Lượt AI, và không hỏi AI Ultra Plus có Báo cáo nâng cao không. **Sửa:** bổ sung cả hai.
- **L2.** Q4 và Q8 không được thân bài trích: FR-27 dòng 288 và §5 dòng 460 nên trỏ tới Q4; §9.1 dòng 517 nên trỏ tới Q8.
- **L3.** UJ-4 dòng 80: lời giới thiệu Premium thiếu "50 Lượt AI/ngày". Dòng 83 thiếu "hoặc tự giảm về đúng giới hạn" (FR-34 dòng 342) và không nhắc Quỹ chung chuyển chỉ đọc. Nên khớp với FR-34.
- **L4.** Chữ "kỳ" trùng với thuật ngữ Kỳ: "số dư đầu kỳ" (dòng 107, 187–188), "kỳ thanh toán" (dòng 331), "số phải trả kỳ này" (dòng 197). **Sửa:** "số dư ban đầu", "chu kỳ thanh toán", "kỳ sao kê".
- **L5.** §3 thiếu các thuật ngữ đang dùng: "Gói trả phí", "chủ Quỹ" (dòng 216), "Hộ beta" (dòng 528), "Ngân sách nâng cao".
- **L6.** FR-20 dòng 258 ghi "trong vòng 5 giây" (tuyệt đối), còn NFR-2 dòng 472 ghi "≤ 5 giây ở 95% trường hợp". **Sửa:** FR-20 trỏ thẳng tới NFR-2.
- **L7.** Danh sách dữ liệu gửi AI ở CR-9 dòng 498 thiếu Mẫu giao dịch, giờ hiện tại và ánh xạ học từ thói quen (FR-41 dòng 397–399, addendum §8 dòng 74, 76). **Sửa:** làm cho CR-9 khớp.
- **L8.** §13 dòng 613 "SM-7, SM-8" trùng với dòng 620 "Mọi ngưỡng SM-1…SM-8". SM-5 dòng 544 không có thẻ. **Sửa:** gộp lại và nói rõ SM-5 có phải giả định không.
- **L9.** Addendum §3 dòng 28–30 thiếu trường cho Người ghi tạm khoá, Quỹ chỉ đọc, chỗ của Lời mời và giá trị `plan` cho AI Ultra Plus. Addendum §4 dòng 35 chỉ liệt kê FR-4 và FR-13 phải thực thi ở máy chủ; nên thêm FR-19 và FR-34 (FR-40 đã có ở §8).
- **L10.** Addendum §8 dòng 78 gọi 50 Lượt AI × 30 ngày là "trần chi phí", còn SM-C4 dòng 553 đo chi phí "trung bình". Nên nói rõ cả hai mốc.
- **L11.** FR-4 dòng 158: câu "Hộ đã đủ 3 Thành viên thì không tạo được Lời mời nào" không nói Lời mời đang chờ có được tính không. Câu này cũng thừa vì giới hạn theo vai trò đã đủ chặn. **Sửa:** "đủ 3 chỗ (gồm Lời mời đang chờ)".
- **L12.** Viết hoa thuật ngữ không đồng nhất: "người dùng" (dòng 363, 372, 392), "trợ lý" (FR-37–FR-40), "gói cao hơn" (dòng 95), "Chủ sản phẩm"/"chủ sản phẩm" (dòng 358 so với dòng 463), "theo hộ" (dòng 29).
- **L13.** FR-39 dòng 385 "tới hết ngày" không nói theo múi giờ nào. FR-40 dùng giờ VN, còn NFR-12 hiển thị theo múi giờ thiết bị. **Sửa:** "00:00 giờ VN, cùng mốc với FR-40".
- **L14.** NFR-3 dòng 473 nói tính năng giống nhau trên mọi nền tảng trừ widget và quảng cáo, nhưng Sign in with Apple chỉ có trên iOS (FR-1) và iOS chỉ ra từ P3. Nên ghi thêm các ngoại lệ này.

---

## Đã kiểm, không có lỗi

- Đánh số FR-1…FR-46, NFR-1…12, CR-1…9, SM-1…8, SM-C1…C4, UJ-1…6, Q1…Q12 liên tục. Mọi FR đều có trong đúng một danh sách giai đoạn ở §9; hạn của CR ở bảng §7 khớp với §9.
- Q10 (hỏi đáp chi tiêu), Q11 (ngưỡng sử dụng hợp lý), Q12 (ngôn ngữ thứ ba) được trích đúng. Không có tham chiếu tới câu hỏi đã xoá (Q5 cũ, Q10 cũ).
- Tham chiếu FR/NFR/CR/SM trong addendum đều trỏ đúng.
- Đa tiền tệ Miễn phí, Ngân sách cơ bản Miễn phí, 5/50/không giới hạn Lượt AI, Lượt AI tính theo Hộ, Lời mời đang chờ chiếm chỗ: các chỗ nhắc tới đều khớp nhau và khớp memlog.
- Các thẻ đã xác nhận ở FR-4/FR-34 (Lời mời chiếm chỗ, không xoá ai, Chủ hộ chọn 1 Người ghi) đã được gỡ đúng theo memlog.
