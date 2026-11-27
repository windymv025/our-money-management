# Validation Report — OurMoney

- **DESIGN.md:** `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md`
- **EXPERIENCE.md:** `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/EXPERIENCE.md`
- **Run at:** 2026-11-25T18:00:49+07:00

## Overall verdict

Cặp spine dùng được làm hợp đồng cho kiến trúc và phát triển story, và truy vết tốt. Mọi token màu có hex và twin `-dark` (29/29), bảng WCAG phủ cả hai chế độ. Tất cả 87 tham chiếu `{token}` đều resolve. Mọi FR P1 ánh xạ tới một trong 40 bề mặt. Bốn hành trình P1 được kể có cao trào và ngoại lệ, và quyền riêng tư Quỹ riêng được spec theo từng bề mặt. Lớp yếu là component: các control của form ghi, biểu đồ, dialog, dải offline, màn khoá và nhiều biến thể hàng có hành vi nhưng không có spec hình, và hoàn toàn không có bảng màu biểu đồ. Thêm vào đó, hai spine cho số breakpoint khác nhau, một số tham chiếu đã cũ hoặc không nhất quán (UX-Q1, "Net" vs "Còn lại"), và khoảng 110 tag `[ASSUMPTION]` không có người chịu trách nhiệm hay điều kiện xem lại.

Hai reviewer bổ sung làm bức tranh nặng hơn. Rà soát chéo với PRD tìm ra hai lỗi high mà rubric không bắt được, và cả hai chạm tới con số hoặc mô hình dữ liệu: quy tắc Carry-over gắn vào `summary-card` dùng chung sẽ đưa con số sai vào Báo cáo và thẻ theo tài khoản (trái FR-54), và đích của chuyển khoản vào Quỹ riêng của người khác (UX-Q11) chưa được định nghĩa, trong khi kiến trúc cần chốt điều này trước. Rà soát trợ năng thêm chín lỗi high: không có chỉ báo focus, trạng thái chọn chỉ dựa vào màu (1.01:1 ở chế độ tối), S11 không có bố cục ở cỡ chữ 200%, cách đọc số tiền chưa định nghĩa ngoài hàng giao dịch, Flutter web chưa có cách đáp ứng NFR-11 trên iPhone, các con số tổng chỉ phân biệt bằng màu, Lịch/Tuần/Tháng không có spec cho trình đọc màn hình, phản hồi khi Lưu và nơi trả focus chưa spec, và bảng Book trên desktop không có mô hình bàn phím. Với spec như hiện tại, luồng ghi và luồng báo cáo mà NFR-11 nêu tên sẽ không đạt. Nhiều phát hiện trùng nhau giữa các reviewer (Net/Còn lại, UX-Q1, breakpoint, tham chiếu FR-25, focus-ring, bảng màu biểu đồ, O-2), nên sửa một chỗ sẽ đóng được nhiều mục cùng lúc.

Tổng cộng 91 phát hiện trên ba reviewer: **0 critical, 15 high, 38 medium, 38 low**. Rubric: 0 / 4 / 14 / 14. Trợ năng: 0 / 9 / 14 / 10. Rà soát chéo PRD: 0 / 2 / 10 / 14.

## Category verdicts

- Flow coverage (Bao phủ luồng) — strong (1 low)
- Token completeness (Độ đầy đủ token) — adequate (1 high · 3 medium · 2 low)
- Component coverage (Độ phủ component) — thin (2 high · 2 medium · 1 low)
- State coverage (Độ phủ trạng thái) — adequate (3 medium · 1 low)
- Visual reference coverage (Độ phủ tham chiếu hình) — adequate (3 low)
- Bloat & overspecification (Phình to và spec thừa) — adequate (1 medium · 3 low)
- Inheritance discipline (Kỷ luật kế thừa) — adequate (1 high · 3 medium · 2 low)
- Shape fit (Khớp hình dạng) — adequate (2 medium · 1 low)

## Severity counts

| Nguồn | Critical | High | Medium | Low | Tổng |
|---|---|---|---|---|---|
| Rubric (review-rubric.md) | 0 | 4 | 14 | 14 | 32 |
| Rà soát khả năng tiếp cận (review-accessibility.md) | 0 | 9 | 14 | 10 | 33 |
| Rà soát chéo với PRD (review-prd-crosscheck.md) | 0 | 2 | 10 | 14 | 26 |
| **Tổng** | **0** | **15** | **38** | **38** | **91** |

## Findings by severity

### Critical (0)

_Không có._

### High (15)

**[Token completeness]** — Không có token màu biểu đồ (§ DESIGN §Components › Biểu đồ phân bổ; §Open items O-3)  
P1 có bốn biểu đồ: phân bổ theo Danh mục (S16), xu hướng nhiều Kỳ (S17), ngân sách so với thực tế (S18) và tài sản ròng (S24). Mock-04 lấp chỗ trống bằng `secondary-container` `#FE932C`, thuộc họ amber và phá quy tắc amber. Code downstream không thể vẽ biểu đồ nào mà không tự bịa màu.  
Fix: Thêm token `chart-1…chart-n` sáng/tối loại trừ sắc amber, kèm kiểm tra tương phản giữa các phần liền kề, trước các story Báo cáo.

**[Component coverage]** — Các control của form ghi (S11) không có spec ở spine nào (§ EXPERIENCE §Component Patterns › S11, §Interaction › Đổi chiều; DESIGN §Components (chỉ có amount-input, keypad, type-selector))  
Gồm bộ chọn Danh mục hai cấp, bộ chọn Tài khoản tiền có nhóm (kể cả mục đích "Quỹ riêng · Lan"), ô ngày-giờ, ô ghi chú với danh sách gợi ý (HV-16), chip Tag/Ảnh thu gọn với hàng thumbnail (HV-12), các trường điều kiện thu gọn (Trả góp, tỷ giá, phí, chuyển khoản ba số tiền) và nút ⇄ đổi chiều. Đây là lõi của UJ-2 và UJ-3.  
Fix: Thêm `picker-sheet` / `list-picker`, `text-field`, `date-time-field`, `collapsible-field`, `photo-thumb` và `swap-button` vào cả hai spine.

**[Component coverage]** — Bảy component có quy tắc hành vi nhưng không có mục trong DESIGN (§ EXPERIENCE §Câu hỏi mở #17)  
Spine tự đánh dấu là UX-Q17: hộp thoại xác nhận, dải offline, chip vai trò, hàng Carry-over, biểu đồ tài sản ròng, thanh hành động chọn nhiều và header nhóm tài khoản. "Tạm dùng token có sẵn" nghĩa là mỗi người làm sẽ style chúng khác nhau.  
Fix: Thêm một mục DESIGN cho từng component, ít nhất có surface, typography và radius.

**[Inheritance discipline]** — Breakpoint mâu thuẫn giữa hai spine (§ DESIGN §Layout & Spacing; EXPERIENCE §Responsive & Platform)  
DESIGN đặt mobile < 640px, tablet 640–1024px, và `account-card` "ba cột từ 640px". EXPERIENCE đặt compact < 600dp, 600–839dp dùng shell mobile, desktop có sidebar ≥ 840dp. Cả hai đều tạm (O-5, UX-Q16), nhưng cho số khác nhau, và code layout Flutter sẽ phải chọn một.  
Fix: Quyết một lần (window class của M3 là lựa chọn tự nhiên cho Flutter) và sửa DESIGN cho khớp.

**[Rà soát khả năng tiếp cận]** — A11Y-01 — Không định nghĩa chỉ báo focus (§ DESIGN.md › Components (không component nào có trạng thái focus, không có token focus); EXPERIENCE.md › Accessibility Floor (chỉ có "có vòng tiêu điểm thấy được"))  
Web desktop (đối soát UJ-3) và Android có bàn phím cứng / switch access cần vòng focus thấy được. Không có màu, độ dày, offset hay hình dạng nào được spec. Highlight focus mặc định của Flutter mờ trên các tông `surface`, và vòng `{colors.primary}` quanh `filter-chip-active` / mục `sidebar-nav` đang active có tỷ lệ 1.00:1 vì `primary-container` = `primary` (O-4). WCAG 2.4.7 (AA); 1.4.11 (AA) cho chỉ báo; 2.4.13 (AAA, làm mục tiêu).  
Fix: Thêm mục `focus-ring` vào DESIGN.md: vòng liền 2px + offset 2px màu `{colors.on-surface}` (sáng 16.3:1 trên surface) / `{colors.on-surface-dark}`, hoặc vòng hai tông (trong `{colors.surface}`, ngoài `{colors.primary}`) để đọc được trên `primary-container`. Nêu trong Components rằng mọi component tương tác (hàng, hàng bảng, chip, phím keypad, segment, mục nav, nút bước) hiện vòng này khi được focus bằng bàn phím.

**[Rà soát khả năng tiếp cận]** — A11Y-02 — Trạng thái chọn của view-switcher, segmented-tabs và bottom-nav chỉ dựa vào màu, và màu gần như không khác nhau (§ DESIGN.md › `view-switcher`, `segmented-tabs`, `bottom-nav` (frontmatter + Components))  
Segment được chọn = nền trắng trên track `surface-container` (1.16:1 sáng, 1.20:1 tối) + chữ `primary` thay cho `on-surface-variant` (1.71:1 sáng, **1.01:1 tối**). Bottom-nav active = `primary` + chữ đậm so với `on-surface-variant` (1.01:1 ở chế độ tối). Người thị lực kém và mù màu không biết cách xem Book nào (Ngày / Lịch / Tuần / …) hay phân tách Báo cáo nào (Danh mục / Tài khoản tiền / Quỹ / Người tạo) đang active, trong khi cả hai đều thuộc luồng báo cáo NFR-11. WCAG 1.4.1 (A); 1.4.11 (AA).  
Fix: Cho segment được chọn một dấu hiệu không phải màu, ≥ 3:1 so với track: ví dụ nền `{colors.primary}` + chữ `{colors.on-primary}` (như `type-selector` đã làm), hoặc gạch dưới / viền 2px `{colors.on-surface}` kèm chữ đậm. Bottom-nav: pill chỉ báo active kiểu M3 sau icon + biến thể icon đặc cho tab active. Thêm cặp này vào bảng tương phản cho cả hai chế độ.

**[Rà soát khả năng tiếp cận]** — A11Y-03 — Form ghi S11 không có bố cục xác định ở cỡ chữ 200% (§ EXPERIENCE.md › Accessibility Floor (bullet đầu), Component Patterns › S11 / `keypad-key`; DESIGN.md › `keypad-key` (`height: 48px` cố định), `amount-input`, biến thể Lưu của `button-primary`, Typography › Co giãn chữ)  
Ở 200% trên điện thoại 390 dp, form xếp chồng: `type-selector` + `amount-input` (biểu thức 28→56px, kết quả 20→40px) + keypad 4×4 (chữ số 18→36px trong phím cố định 48px, bị cắt) + thanh Lưu dính ("Lưu · 392.000 ₫" ở 18→36px) + Danh mục / Tài khoản / Ngày / Ghi chú. Riêng keypad và thanh dính đã có thể lấp đầy màn hình, khiến các trường không với tới được, và phím `height: 48px` cố định cắt mất glyph. Spine chỉ nói thanh Lưu vẫn dính và nhãn được xuống dòng. NFR-11 biến luồng này thành yêu cầu cứng. WCAG 1.4.4 (AA); 1.4.10 (AA, web).  
Fix: Trong Accessibility Floor, spec S11 ở 200%: phím keypad dùng `minHeight: 48px` (không phải chiều cao cố định) và có thể giới hạn co giãn glyph khoảng 1.5× mà vẫn giữ semantics; toàn bộ form phía trên thanh dính cuộn được; keypad thu gọn được (chevron) để lộ các trường; thanh Lưu có thể bỏ số tiền khỏi nhãn ở ≥ 175% và giữ nó trong nhãn semantics; biểu thức xuống dòng hoặc cuộn ngang, dòng kết quả không bao giờ bị cắt. Thêm một frame Stitch/mock cho S11 ở 200% trước khi build.

**[Rà soát khả năng tiếp cận]** — A11Y-04 — Cách đọc số tiền chỉ được spec cho hàng giao dịch; dấu, đơn vị tiền và locale đọc chưa định nghĩa (§ EXPERIENCE.md › Accessibility Floor (câu của hàng), Voice and Tone › Định dạng số tiền, Câu hỏi mở UX-Q3; DESIGN.md › Typography › Số tiền, O-7)  
Engine TTS đọc U+2212 "−" không nhất quán (thường im lặng), đọc "₫" thành không gì hoặc "dong sign", và TTS tiếng Anh đọc `392.000 ₫` thành "three hundred ninety-two point zero zero zero". Chỉ `transaction-row` có dạng đọc xác định. Chưa phủ: thẻ tóm tắt (Thu / Chi / Còn lại), tổng phụ nhóm ngày, số dư tài khoản (kể cả số dư âm của thẻ tín dụng / khoản vay, O-7), dòng kết quả của amount-input, nhãn nút Lưu, ô số tiền của `book-table`, số Ngân sách, tổng trên widget, chuyển khoản có phí, số tiền ngoại tệ có "≈ X ₫". Quy tắc tạm UX-Q3 (Chi âm hiện `+25.000 ₫` màu thu trong Danh mục Chi) sẽ bị đọc thành Thu trừ khi nhãn đọc nói "hoàn tiền / Chi âm". WCAG 1.3.1 (A); 4.1.2 (A); 3.1.2 (AA).  
Fix: Thêm quy tắc "Đọc số tiền" vào Accessibility Floor: mọi số tiền có nhãn semantics tường minh dựng từ giá trị, không bao giờ từ glyph hiển thị — từ chỉ loại + độ lớn + tên tiền tệ theo ngôn ngữ UI, ví dụ "Chi 392.000 đồng", "Thu 5 triệu đồng", "Chuyển khoản 2.000.000 đồng, Techcombank sang MoMo, phí 3.300 đồng", "Còn lại âm 1.200.000 đồng", "Dư nợ 4.500.000 đồng", "Hoàn tiền 25.000 đồng, Ăn uống". Truyền locale UI vào semantics để dùng đúng giọng TTS. Giải quyết UX-Q3 kèm luôn dạng đọc.

**[Rà soát khả năng tiếp cận]** — A11Y-05 — Lỗ hổng nền tảng của Flutter web (PWA): cây semantics và cỡ chữ hệ thống (§ EXPERIENCE.md › Responsive & Platform (Web điện thoại, Web máy tính), Accessibility Floor; PRD NFR-11)  
Lan, người ghi chính trong UJ-2, dùng PWA trên iPhone. Flutter web không dựng DOM trợ năng cho tới khi semantics được bật (mặc định người dùng VoiceOver phải tìm một nút ẩn "Enable accessibility" trước). Safari iOS không truyền cỡ Dynamic Type của hệ thống vào nội dung web, nên "cỡ chữ hệ thống tới 200%" không thể đạt trên web iPhone chỉ qua cài đặt OS. Render bằng canvas cũng bỏ qua chế độ forced-colours / tương phản cao trên desktop. Spine tuyên bố web điện thoại ngang tính năng mà không nói NFR-11 được đáp ứng ở đó thế nào. WCAG 4.1.2 (A); 1.4.4 (AA).  
Fix: Thêm dòng "Khả năng tiếp cận trên bản web" vào Responsive & Platform: bật semantics ngay khi khởi động trên web (không có bước opt-in); co giãn chữ trên web đến từ zoom trình duyệt (zoom trang aA của Safari, Ctrl/Cmd +) tới 200%, và layout phải reflow ở 320 CSS px; thêm cài đặt "Cỡ chữ" trong app ở Cài đặt › Hiển thị (100–200%) làm đường bảo đảm trên web iPhone. Ghi giới hạn forced-colours là giới hạn đã biết. Báo cho kiến trúc như một ràng buộc nền tảng.

**[Rà soát khả năng tiếp cận]** — A11Y-06 — Màu là dấu hiệu duy nhất trên nhiều con số tổng, và màu chữ thu/chi có độ sáng gần bằng nhau (§ DESIGN.md › `day-group-header` (tổng phụ màu `income-text` / `expense-text`, không nêu dấu hay nhãn), các ô `summary-card`; EXPERIENCE.md › HV-8 (Lịch / Tuần / Tháng: "Thu, Chi, Còn lại từng ngày"), số dư âm của `account-card` (O-7), số Còn lại / Net màu `primary`)  
Quy tắc không-chỉ-dùng-màu được nêu cho hàng giao dịch, nhưng tổng phụ nhóm ngày, ô ngày trên lịch, hàng tuần / tháng, số "Còn lại" khi âm, và số dư âm không có dấu hay nhãn nào được spec. `income-text` so với `expense-text` có độ sáng chênh 1.15:1 — với mù màu đỏ-lục hoặc thang xám chúng trông như nhau. Quy ước lịch của Money Manager (hai số màu mỗi ô, không nhãn) chính là thứ sẽ bị chép. WCAG 1.4.1 (A).  
Fix: Mở rộng bullet "Không chỉ dùng màu" cho mọi con số tổng: mọi tổng thu mang `+` và mọi tổng chi mang `−` (hoặc nhãn / icon "Thu"/"Chi"); trong ô Lịch dùng vị trí cố định (Thu trên, Chi dưới) kèm dấu; Còn lại dùng `−` khi âm; số dư âm hiện `−` (giải quyết O-7 bằng dấu, không bằng màu). Thêm ghi chú component trong DESIGN.md `day-group-header` và ô lịch tương lai.

**[Rà soát khả năng tiếp cận]** — A11Y-07 — Các cách xem Lịch, Tuần và Tháng không có spec cho trình đọc màn hình hay chữ lớn (§ EXPERIENCE.md › HV-8, Component Patterns › `view-switcher`; DESIGN.md (không có component lịch))  
Lưới tháng 7 cột trên điện thoại 390 dp cho mỗi ô khoảng 50 dp; ba số tiền mỗi ngày ("Thu, Chi, Còn lại") không vừa ở 100%, càng không vừa ở 200%. Dạng đọc của ô ngày (ngày, thứ, các tổng, chấm ghi chú ngày) chưa định nghĩa, cũng như cách trình đọc màn hình di chuyển qua lưới hay "chạm ngày → Ngày" đọc gì. Chấm ghi chú ngày `[ASSUMPTION]` là dấu hiệu chỉ bằng màu/hình. Các cách xem Book thuộc UJ-2, và Lịch có thể là màn khởi đầu của người dùng (I). WCAG 1.3.1 (A); 1.4.4 (AA); 1.4.10 (AA, web); 2.4.6 (AA); 4.1.2 (A).  
Fix: Thêm quy tắc ô lịch: mỗi ô là một mục focus được, nhãn "Thứ Ba, 24 tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng, có ghi chú"; ngày không có giao dịch vẫn focus được với "không có Giao dịch"; ô chỉ hiện tối đa một con số (ví dụ Chi, kèm dấu) khi cỡ chữ > 130%, hoặc chuyển sang bố cục danh sách theo tuần; chấm ghi chú ngày có nhãn semantics. Hàng Tuần/Tháng đọc là "Tuần 3, 16–22/11: Thu …, Chi …, Còn lại …".

**[Rà soát khả năng tiếp cận]** — A11Y-08 — Chưa spec phản hồi khi Lưu và nơi trả focus sau khi S11 đóng (§ EXPERIENCE.md › State Patterns ("Offline, đang ghi": nút thành "Đã lưu trên máy này" rồi form đóng), Key Flow UJ-2 bước 5–6, Interaction › Desktop (Esc đóng form, dialog/side panel))  
Lời xác nhận nằm trong cái nút sắp biến mất; người dùng trình đọc màn hình không nghe gì hoặc nghe một thông báo bị cắt, và focus rơi vào chỗ không xác định (thường là đầu Home). Tương tự với dialog, side panel trên desktop, bottom sheet và thao tác xoá ở S12. Đây là luồng ghi lõi mà NFR-11 nêu tên. WCAG 4.1.3 (AA); 2.4.3 (A); 3.2.1/3.2.2.  
Fix: Thêm vào Accessibility Floor: khi Lưu, phát thông báo trạng thái lịch sự "Đã lưu Chi 392.000 đồng trên máy này, chờ đồng bộ" (hoặc "đã lưu" khi có mạng); trả focus về control đã mở S11 (FAB, chip Mẫu, nút ghi nhanh, hàng bảng / nút "Giao dịch mới"); trên desktop, focus vào hàng bảng vừa thêm. Mọi dialog / sheet / side panel giữ focus bên trong khi mở và trả focus về nơi mở khi đóng.

**[Rà soát khả năng tiếp cận]** — A11Y-09 — Không có mô hình bàn phím cho bảng Book, bộ lọc và chọn hàng loạt trên desktop (§ EXPERIENCE.md › S14, Interaction › Chọn nhiều, Lọc và tìm, Desktop; DESIGN.md › `book-table`, `filter-chip`)  
Spine nói "Desktop dùng được hoàn toàn bằng bàn phím" nhưng không nói bằng cách nào: bảng hàng trăm hàng với cột checkbox thành 2+ điểm Tab mỗi hàng; hàng mở S12 thế nào (Enter? link trong ô Danh mục?); chip lọc mở và đóng menu chọn nhiều thế nào (Esc); "Chọn tất cả kết quả" liên quan gì tới checkbox ở header; focus đi đâu khi thanh hành động hàng loạt xuất hiện; không có lối tắt vượt qua 8 mục sidebar + switcher + hàng lọc trước khi tới bảng. UJ-3 là key flow trên desktop. WCAG 2.1.1 (A); 2.4.1 (A); 2.4.3 (A); 1.3.1 (A).  
Fix: Thêm khối "Bàn phím trên desktop": book-table là bảng dữ liệu có header cột; hàng dùng roving focus (một điểm Tab vào bảng, ↑/↓ giữa các hàng, Space bật/tắt checkbox của hàng, Enter mở S12); checkbox header chọn các hàng đang hiện và đọc "Đã chọn N"; khi có ≥ 1 hàng được chọn, thanh hành động với tới được bằng một Tab hoặc phím tắt và đọc số lượng; chip lọc là menu button (Enter/Space mở, mũi tên di chuyển, Esc đóng và trả focus về chip); có skip link "Bỏ qua tới bảng Giao dịch" và thứ tự landmark: sidebar, bộ lọc, thẻ tóm tắt, bảng.

**[Rà soát chéo với PRD]** — H1 — Carry-over bị gộp vào mọi thẻ tóm tắt, kể cả Báo cáo và thẻ theo tài khoản ở S14 (§ Spine: EXPERIENCE §Component Patterns › `{components.summary-card}`; HV-9 · PRD: FR-54 (bullet 3 và 6), FR-24, FR-26)  
Spine ghi "Khi Carry-over bật, Còn lại gồm phần chuyển sang (FR-54)" và HV-9 "Còn lại của Period card gồm phần chuyển sang". PRD ghi "Dòng chuyển sang hiện ở cách xem Ngày, Lịch và Tổng kết; cách xem Tuần và Tháng không có dòng này" và "Dòng chuyển sang không tính vào báo cáo Thu/Chi (FR-24) hay Ngân sách (FR-26)". Vì quy tắc gắn vào component dùng chung, nó áp cho tóm tắt Báo cáo (S16), tổng theo bộ lọc và thẻ theo tài khoản (S14) — trái FR-54. Thẻ Kỳ ở Home không phải một cách xem Book, nên gộp carry-over ở đó vượt quá PRD. Developer build một widget summary-card sẽ mang con số sai vào Báo cáo.  
Fix: Gỡ quy tắc carry-over khỏi component và đặt lên các bề mặt FR-54 nêu: Book › Ngày, Lịch, Tổng kết. Nêu rõ Báo cáo, Ngân sách, Book › Tuần/Tháng, thẻ theo tài khoản S14 và tổng theo bộ lọc loại trừ nó. Quyết thẻ Kỳ ở Home theo Book › Tổng kết (gộp) hay theo Báo cáo (loại), đánh dấu `[ASSUMPTION]` và thêm vào câu hỏi mở.

**[Rà soát chéo với PRD]** — H2 — Đích của chuyển khoản vào Quỹ riêng của thành viên khác chưa định nghĩa khi người đó có hơn một Quỹ riêng (UX-Q11) (§ Spine: EXPERIENCE §Quyền riêng tư, dòng "Bộ chọn Tài khoản tiền (S11)"; HV-17; UX-Q11 · PRD: FR-13 (bullet Q15); addendum §4, §5)  
Chuyển khoản phải rơi vào đúng một tài khoản cụ thể, vì số dư Quỹ của chủ thay đổi. Nếu Lan có hai Quỹ riêng, spine không có cách nào để Minh chọn một, và "gộp thành một đích" không có tài khoản đích xác định. Lựa chọn này quyết định mô hình dữ liệu và thiết kế quyền riêng tư phía máy chủ: handle mờ theo thành viên hay ID mờ theo Quỹ, và có lộ số lượng Quỹ riêng hay không. Kiến trúc cần nó được chốt trước. Nhãn cũng không nhất quán: bộ chọn hiện "Quỹ riêng · Lan" (có tên chủ), còn hàng kết quả là "Techcombank → (khoá) Quỹ riêng" (không có chủ). PRD §3 nói nhãn là "Quỹ riêng", không tên.  
Fix: Đẩy UX-Q11 lên PM như một mục chặn giai đoạn. Phương án: (a) mỗi Quỹ riêng một mục, hiện mờ "Quỹ riêng 1/2 · Lan" (lộ số lượng); (b) mỗi thành viên một mục, rơi vào Quỹ mà chủ chỉ định làm hộp nhận (cần thêm một cài đặt ở FR-13). Sau đó làm nhãn hàng Book khớp bộ chọn, có hay không có tên chủ, và gắn với câu chữ PRD §3.

### Medium (38)

**[Token completeness]** — Giá trị component chứa màu thô không có twin tối (§ DESIGN frontmatter `components.*.shadow`, `quick-record-button`)  
`quick-record-button.panelBackground` là `linear-gradient(rgba(156,242,232,0.4), #E2E7FF)`, mã cứng `surface-container-high` của chế độ sáng. Mọi shadow đều nhuốm jade `rgba(15,118,110,…)`. Điều này trái quy tắc frontmatter "Every light key has a '-dark' twin. Do not derive dark values in code".  
Fix: Diễn đạt gradient qua `{colors.primary-fixed}` / `{colors.surface-container-high}`, và thêm token shadow `elevation-1/2` có biến thể tối (hoặc nói rõ chế độ tối không có shadow).

**[Token completeness]** — Thiếu token cho một số trạng thái tương tác (§ DESIGN §Components toggle-switch, button-primary; EXPERIENCE §Accessibility Floor, §Component Patterns button-primary)  
Track bật của toggle chỉ là `[ASSUMPTION]` (`{colors.primary}`). Không có token focus-ring dù Accessibility Floor yêu cầu vòng tiêu điểm thấy được trên desktop. Không có trạng thái disabled cho `button-primary` dù EXPERIENCE ghi "Tắt khi chưa hợp lệ". Không có trạng thái lỗi cho ô nhập.  
Fix: Thêm token `toggle-switch.trackOn`, `focus-ring`, `button-primary.disabled*` và `field-error`.

**[Token completeness]** — O-2 vẫn còn hai lỗi tương phản, bản sửa đề xuất chưa được áp dụng (§ DESIGN §Colors › Độ tương phản; §Open items O-2)  
Chữ meta `{colors.outline}` trên `{colors.surface}` là 4.27:1, và `transaction-row.metaColor` vẫn là `outline`. Track tắt của toggle là 1.70:1 ở chế độ sáng và 2.04:1 ở chế độ tối.  
Fix: Quyết ngay. Các thay thế `[ASSUMPTION]` (`on-surface-variant` cho meta, viền `outline` cho track tắt) rẻ và đóng cả hai lỗi.

**[Component coverage]** — Nhiều bề mặt được nêu tên nhưng không spine nào spec hình (§ EXPERIENCE §State, HV-8, HV-10; DESIGN O-7)  
Màn khoá S6 và bàn phím PIN (bước 1 của UJ-2); các ô Lịch/Tuần/Tháng/Tổng kết của Book; biểu đồ ngân sách-thực tế và biểu đồ xu hướng; bottom sheet (`rounded.xl` là `[ASSUMPTION]`); phản hồi lưu "Đã lưu trên máy này" (snackbar hay nút biến hình); khối trạng thái trống; skeleton; thẻ Ghi chú ngày S15 với màu tuỳ chọn.  
Fix: Thêm mục component cho từng cái, hoặc một pattern chung (empty-state, skeleton, sheet, snackbar) để các bề mặt dùng lại.

**[Component coverage]** — Một số biến thể có hành vi nhưng không có spec hình (§ DESIGN O-7; EXPERIENCE §Interaction › Chọn nhiều, Desktop)  
(a) Góc nhìn chủ Quỹ của `private-fund-badge` hiện tên Quỹ kèm khoá (EXPERIENCE), nhưng DESIGN ghi "Không tên Quỹ". (b) Nhãn phụ "Điều chỉnh" và "Tính như Chi" của `transaction-row`, số tiền âm (UX-Q3), phí chuyển khoản, chỉ báo ảnh và hàng lỗi bị máy chủ từ chối đều chưa có style. (c) `book-table` không có cột checkbox chọn hay chọn tất cả, dù §Interaction › Chọn nhiều yêu cầu trên desktop. (d) Form ghi trên desktop dạng dialog hoặc side panel không có spec hình.  
Fix: Thêm các biến thể này vào mục DESIGN hiện có.

**[State coverage]** — Không có trạng thái cho Hộ chưa có Tài khoản tiền hoặc Danh mục (§ EXPERIENCE §State › Trống: Hộ mới)  
S3 tạo Hộ mà không có cả hai; chỉ đường nhập file trong UJ-1 lấp chúng. S11 và khối "Số dư" ở Home không có hành vi xác định khi thiếu.  
Fix: Thêm một dòng: S11 làm gì khi chưa có Tài khoản tiền (tạo ngay tại chỗ, hoặc chặn kèm link tới S25) và Home hiện gì.

**[State coverage]** — Không phủ thay đổi tư cách thành viên khi app đang mở (§ EXPERIENCE §State › Lỗi lưu)  
Bị xoá khỏi Hộ, Hộ bị Chủ hộ xoá, hay bị hạ vai trò khi app đang mở hoặc form đang sửa dở đều không được phủ. Chỉ có trường hợp "máy chủ từ chối thay đổi".  
Fix: Thêm các dòng nói người dùng được đưa tới đâu, bản nháp chưa đồng bộ xử lý ra sao, và câu chữ hiển thị.

**[State coverage]** — Thiếu một số trạng thái trống, tiến trình và lỗi (§ EXPERIENCE §State Patterns)  
Trống: khoảng Báo cáo không có dữ liệu, chưa đặt Ngân sách (S18), danh sách Quỹ (S29), biểu đồ tài sản ròng khi có ít hơn 2 Kỳ. Tiến trình: nhập file lớn (S35). Lỗi: mất mạng giữa lúc nhập, tạo file xuất, tải ảnh lên (giới hạn dung lượng hoặc số lượng).  
Fix: Mở rộng các dòng trạng thái trống và lỗi cho các bề mặt này.

**[Bloat & overspecification]** — Tường thuật nguồn gốc rải khắp hai spine (§ DESIGN Brand, Colors, Typography, Elevation, Shapes, Components; EXPERIENCE các quy tắc hành vi (mock-02, mock-04, mock-05))  
Trong DESIGN, các mục Brand, Colors, Typography, Elevation, Shapes và Components đều có ghi chú bên lề kiểu "Đã bỏ khỏi Stitch…", "Văn bản Stitch gán…" hay "mock lệch". Trong EXPERIENCE, ghi chú lệch mock nằm ngay trong quy tắc hành vi (lệch nav của mock-02, "mock-02 trả 0 là lỗi", cột *Synced* của mock-05, dòng tổng hợp của mock-04). Đây là lịch sử và danh sách sửa mock, không phải hợp đồng. Người dùng spine phải tự lọc, và nội dung này sẽ mục khi mock được làm lại.  
Fix: Chuyển sang `.memlog.md` và mock-fix brief; chỉ giữ kết quả nên/không nên (đã có trong Do's and Don'ts).

**[Inheritance discipline]** — Con số Kỳ ở Home là "Net" trong DESIGN nhưng "Còn lại" trong EXPERIENCE (§ DESIGN L419, L456, L483, L506, L568 vs EXPERIENCE L148)  
EXPERIENCE gọi *Net* là lệch thuật ngữ (EN *Remaining*). DESIGN dùng "Net" ở §Colors (bullet Jade), bảng Typography (dòng Currency), cả hai bảng tương phản ("Net trên thẻ Kỳ") và eyebrow của `summary-card` "Net this Period".  
Fix: Đổi thành Còn lại / Remaining trong toàn bộ DESIGN.

**[Inheritance discipline]** — UX-Q1 đã cũ (§ EXPERIENCE UJ-2 bước 4; §Câu hỏi mở #1)  
PRD UJ-2 nay ghi `350000+42000` với phím `000`, và memlog (dòng 75) ghi là đã giải quyết. EXPERIENCE UJ-2 bước 4 vẫn ghi "PRD UJ-2 ghi `350+42` … UX-Q1", và §Câu hỏi mở #1 vẫn hỏi PM.  
Fix: Bỏ phần ngoặc ở bước 4 và đóng UX-Q1.

**[Inheritance discipline]** — Tham chiếu chéo về màu Thu/Chi do người dùng chọn bị gãy (§ DESIGN §Colors (mở đầu và quy tắc tương phản cuối); EXPERIENCE §Accessibility Floor, S34)  
DESIGN §Colors nói quy tắc PRD nằm ở "§4.5" (thực ra là FR-25, thuộc §4.7) và "hành vi ở EXPERIENCE.md". EXPERIENCE chỉ nói màu tuỳ chọn không được làm mất ý nghĩa, không spec hành vi bộ chọn màu hay chốt chặn tương phản cho sáng và tối.  
Fix: Sửa tham chiếu thành FR-25, và thêm hành vi bộ chọn màu vào EXPERIENCE (danh sách preset hay chọn tự do, giá trị icon và chữ tách riêng, tương phản tối thiểu ở cả hai chế độ).

**[Shape fit]** — Thiếu mục Inspiration & Anti-patterns dù đã được kích hoạt (§ EXPERIENCE (không có mục); memlog dòng 60–62)  
Memlog ghi một sản phẩm tham chiếu với quy tắc "theo hành vi Money Manager" và nhiều loại bỏ tường minh: chế độ đối soát của Stitch, tỷ lệ chia và "ai nợ ai", huy hiệu sức khoẻ, chuông thông báo, và từ vựng bị cấm. Nội dung đó đang rải ở DESIGN Brand và Do's, bảng Voice của EXPERIENCE, và phần mở đầu HV.  
Fix: Thêm một mục ngắn "Inspiration & Anti-patterns": vay gì từ Money Manager và Stitch, loại gì và vì sao. Trỏ tới nó từ quy tắc ưu tiên trong Foundation.

**[Shape fit]** — Khoảng 110 tag `[ASSUMPTION]` và UX-Q1…Q17 không có người chịu trách nhiệm hay điều kiện xem lại (§ EXPERIENCE (84 tag), DESIGN (27 tag), §Câu hỏi mở; memlog dòng 77)  
Quyết định trong memlog về phân loại mục mở (dòng 77) đòi cả hai, và các tag không đánh dấu cái nào chặn giai đoạn. Mục chịu lực trộn lẫn với mục thẩm mỹ: Material 3 làm nền UI (UX-Q15), breakpoint, nav 4 khe của Viewer, phản hồi lưu khi offline, và hành vi Trả góp khi đổi Tài khoản tiền (UX-Q9).  
Fix: Gắn mỗi tag với người chịu trách nhiệm, điều kiện xem lại và có chặn hay không; đưa các mục chặn lên §Câu hỏi mở.

**[Rà soát khả năng tiếp cận]** — M-01 — Lỗi biểu thức số tiền: thông điệp, các trường hợp và cách thông báo chưa định nghĩa (§ EXPERIENCE.md › Interaction › Ô số tiền; Component Patterns › `button-primary` ("Tắt khi chưa hợp lệ, có dòng lý do bên dưới"))  
Chỉ spec "biểu thức bắt đầu bằng + × ÷ không hợp lệ: dòng kết quả báo lỗi". Chưa định nghĩa: văn bản lỗi, toán tử ở cuối (`350000+`), chia cho 0, hai toán tử liền nhau, kết quả vượt mức tối đa, số tiền trống khi Lưu, lỗi hiển thị thế nào (chỉ bằng màu `{colors.error}`?), và lý do Lưu bị tắt có được gắn với nút cho trình đọc màn hình không. WCAG 3.3.1 (A); 3.3.3 (AA); 1.4.1 (A); 4.1.3 (AA).  
Fix: Bảng trạng thái biểu thức với câu chữ Việt/Anh chính xác (ví dụ "Chưa đủ phép tính — xoá dấu + ở cuối", "Không chia cho 0", "Số tiền vượt giới hạn"); lỗi = icon lỗi + chữ màu `{colors.error}`; dòng kết quả là live region lịch sự, đọc sau một khoảng dừng ngắn (không phải mỗi lần gõ); nút Lưu bị tắt đưa lý do vào semantics hint.

**[Rà soát khả năng tiếp cận]** — M-02 — Vùng chạm nhỏ hơn mức sàn 48 dp chính spine đặt ra (§ DESIGN.md › `quick-record-button` (`minHeight: 44px`), `household-switcher` (`minHeight: 44px`), `filter-chip` (≈ 26px cao, có ✕ bên trong), `toggle-switch` (cao 28px), nút bước của `period-selector` 32/36px, `view-switcher` (chưa nêu chiều cao), checkbox trong `book-table` (chưa nêu kích thước); EXPERIENCE.md › Accessibility Floor (≥ 48 dp kể cả chip))  
DESIGN và EXPERIENCE bất đồng; 44px đạt WCAG 2.5.8 (24px) nhưng không đạt chuẩn Android 48 dp mà spine đã chọn. Nút ✕ xoá trong chip là vùng chạm nhỏ thứ hai nằm bên trong chip. WCAG 2.5.8 (AA); chuẩn Android / Material 48 dp.  
Fix: Thêm `minTouchTarget: 48px` cho mọi component tương tác trong DESIGN.md (kích thước hình có thể nhỏ hơn, vùng chạm mở rộng); đổi `quick-record-button` và `household-switcher` thành 48px; làm ✕ của chip thành vùng chạm 48 dp riêng hoặc dùng "chạm chip đang bật → xoá"; checkbox trên desktop có vùng chạm ≥ 24×24 CSS px.

**[Rà soát khả năng tiếp cận]** — M-03 — Tương tác chỉ bằng cử chỉ, không có phương án thay thế (§ EXPERIENCE.md › Interaction › Chọn nhiều (nhấn giữ là cách duy nhất vào chế độ chọn nhiều trên mobile), HV-15 / Danh mục (kéo để sắp xếp `[ASSUMPTION]`), HV-12 (vuốt giữa các ảnh))  
Nhấn giữ không tự khám phá được và cần custom action cho TalkBack; kéo để sắp xếp không có phương án một con trỏ; vuốt ảnh là cử chỉ theo đường đi. WCAG 2.5.7 (AA); 2.5.1 (A); 4.1.2 (A).  
Fix: Thêm hành động "Chọn" hiện rõ trong app bar của Book (overflow) và custom action semantics "Chọn nhiều" trên mỗi hàng; sắp xếp bằng nút "Di chuyển lên / xuống" hoặc menu di chuyển ở chế độ sắp xếp; trình xem ảnh có nút trước/sau và nhãn "ảnh 2 trên 5".

**[Rà soát khả năng tiếp cận]** — M-04 — Phần tử dính và trong suốt có thể che mục đang được focus (§ DESIGN.md › `book-table` (`amountSticky: right`), `top-app-bar` / `bottom-nav` (cố định, làm mờ); EXPERIENCE.md › thanh Lưu dính của S11)  
Tab qua các ô bảng khi đang cuộn ngang đặt ô được focus dưới cột Số tiền dính; trên web mobile có bàn phím cứng, ô Ghi chú / Ngày đang focus có thể nằm dưới thanh Lưu dính hoặc bottom-nav. WCAG 2.4.11 Focus Not Obscured (Minimum) (AA, mới ở 2.2).  
Fix: Nêu rằng khi focus đổi, phần tử được focus cuộn ra hoàn toàn khỏi vùng dính (scroll padding = kích thước vùng dính); với focus theo hàng (A11Y-09), bảng focus cả hàng, không focus từng ô.

**[Rà soát khả năng tiếp cận]** — M-05 — Chưa spec nhãn form và mô hình nhập của ô số tiền (§ EXPERIENCE.md › thứ tự trường S11; DESIGN.md › `amount-input` (không có nhãn hiện, chỉ có ký hiệu tiền tệ), chip "Ảnh" / "Tag")  
Không có quy tắc nhãn hiện thường trực cho Danh mục / Tài khoản / Ngày / Ghi chú (trường chỉ có placeholder rất có thể đến từ mock Stitch). Ô số tiền là ô tuỳ biến điều khiển bằng keypad: tên trợ năng ("Số tiền, Chi"), giá trị (biểu thức + kết quả), và hành vi với bàn phím cứng trên điện thoại / tablet hoặc khi bàn phím hệ thống bị chặn đều chưa định nghĩa. WCAG 3.3.2 (A); 1.3.1 (A); 2.5.3 (A); 4.1.2 (A).  
Fix: Quy tắc: mọi trường có nhãn hiện thường trực (không chỉ placeholder); ô số tiền đọc "Số tiền, [loại], [biểu thức], bằng [kết quả]"; nhận chữ số và toán tử từ bàn phím cứng trên mọi nền tảng; không mở bàn phím hệ thống khi chạm (trên web tương đương `inputmode="none"`) nhưng vẫn là ô văn bản sửa được với công nghệ hỗ trợ.

**[Rà soát khả năng tiếp cận]** — M-06 — Thời gian khoá app có thể bỏ mất bản ghi đang nhập; chưa spec trợ năng của bàn phím PIN (§ EXPERIENCE.md › State › App bị khoá, S6; PRD FR-2)  
Không nói bản nháp S11 có sống sót qua lần khoá không; người gõ chậm, người dùng switch access và trình đọc màn hình chính là những người gặp timeout giữa chừng. Semantics của bàn phím PIN (không đọc chữ số, "đã nhập 3 trên 6"), lỗi sai PIN và phương án WebAuthn trên web chưa định nghĩa; bàn phím PIN tuỳ biến chặn trình quản lý mật khẩu và thao tác dán. WCAG 2.2.1 (A); 3.3.1 (A); 3.3.8 (AA).  
Fix: Khoá app giữ nguyên form đang mở và quay lại form sau khi mở khoá; tuỳ chọn timeout gồm một giá trị dài và "chỉ khi chuyển app"; phím PIN có nhãn, chữ số đã nhập chỉ đọc số lượng, sai PIN được báo bằng chữ; "Quên PIN → đăng nhập lại" được ghi là phương án không dựa vào trí nhớ (3.3.8), và trên web ô PIN nhận dán / tự điền từ trình quản lý mật khẩu.

**[Rà soát khả năng tiếp cận]** — M-07 — Xung đột đồng bộ và việc máy chủ từ chối không được báo cho người dùng (§ EXPERIENCE.md › State › Xung đột sửa offline ("Không có hộp thoại"), Lỗi lưu / máy chủ từ chối; ngoại lệ Key Flow UJ-2)  
Bản sửa của người dùng có thể bị ghi đè lặng lẽ (chỉ thấy sâu trong S12 › Lịch sử sửa). Từ chối hiện trên hàng, nhưng không có gì báo cho người dùng trình đọc màn hình (hay bất kỳ ai chưa cuộn tới đó) rằng một hàng bị lỗi. WCAG 3.3.1 (A); 4.1.3 (AA).  
Fix: Thông báo không chặn trên hàng bị ảnh hưởng ("Bản sửa của bạn không được giữ — xem Lịch sử sửa") và một dòng ở Home "N thay đổi cần xem lại" (role status, link tới danh sách đã lọc); mỗi lần từ chối được thông báo một lần dưới dạng trạng thái lịch sự kèm lý do và cách khắc phục.

**[Rà soát khả năng tiếp cận]** — M-08 — Chưa định nghĩa các thông báo trạng thái ngoài việc Lưu (§ EXPERIENCE.md › Dải trạng thái offline; "Totals for this filter" ("N Giao dịch khớp"); Thanh hành động chọn nhiều (số lượng); "N Giao dịch chờ đồng bộ" (`role="status"`))  
Chuyển offline / online, số kết quả lọc, số lượng chọn hàng loạt và tiến trình nhập thay đổi lặng lẽ với người dùng trình đọc màn hình; ngược lại, vùng status trên số chờ đồng bộ có thể đọc lại ở mỗi nhịp đồng bộ. WCAG 4.1.3 (AA).  
Fix: Spec: dải offline đọc một lần khi kết nối đổi ("Mất mạng — vẫn ghi được, sẽ đồng bộ sau" / "Đã có mạng"); kết quả lọc đọc "N Giao dịch khớp" sau khi lọc ổn định; thanh chọn đọc "Đã chọn N"; số chờ đồng bộ chỉ đọc khi về 0 hoặc khi đổi sau một lần lưu, không đọc liên tục.

**[Rà soát khả năng tiếp cận]** — M-09 — Track toggle (O-2) vẫn mở; trạng thái bật chưa định nghĩa (§ DESIGN.md › `toggle-switch`, O-2)  
Track tắt 1.70:1 sáng / 2.04:1 tối; bản sửa (viền outline) mới chỉ là đề xuất `[ASSUMPTION]`, và trạng thái bật chưa định nghĩa. Toggle điều khiển kết quả báo cáo ("Loại Giao dịch điều chỉnh") trong luồng báo cáo NFR-11. WCAG 1.4.11 (AA); 1.4.1 (A).  
Fix: Đóng O-2: tắt = viền 2px `{colors.outline}` (4.50:1 trên trắng, 4.96 tối) + thumb `{colors.outline}`; bật = track `{colors.primary}` + thumb trắng có icon dấu check (kiểu M3) để trạng thái không phụ thuộc màu.

**[Rà soát khả năng tiếp cận]** — M-10 — Bảng màu biểu đồ (O-3) và phương án thay thế biểu đồ chưa đủ (§ DESIGN.md › Biểu đồ phân bổ, O-3; EXPERIENCE.md › Accessibility Floor (biểu đồ), Biểu đồ tài sản ròng (S24), Ngân sách (S18), Xu hướng (S17))  
Không có quy tắc tương phản cho phần biểu đồ so với track và giữa các phần với nhau; chấm chú giải 8px chỉ bằng màu. Quy tắc văn bản thay thế nêu "biểu đồ báo cáo", nhưng biểu đồ tài sản ròng nằm ở Tài khoản tiền, và vị trí của ngân sách-thực tế / xu hướng còn mở (UX-Q4). WCAG 1.4.11 (AA); 1.4.1 (A); 1.1.1 (A).  
Fix: Khi đóng O-3: mỗi phần ≥ 3:1 so với track hoặc được tách bằng khe 2px `{colors.surface}`; mục chú giải luôn có tên + giá trị + %; mọi biểu đồ (S16, S17, S18, tài sản ròng S24, widget) có danh sách / bảng dữ liệu kề bên hoặc bật được và một nhãn tóm tắt một dòng ("Chi lớn nhất: Ăn uống 4.200.000 đồng, 38%").

**[Rà soát khả năng tiếp cận]** — M-11 — Màu Thu/Chi do người dùng chọn không có chốt chặn tương phản (§ DESIGN.md › Colors ("cần cùng kiểm tra này … hành vi ở EXPERIENCE.md"); EXPERIENCE.md › S34 Hiển thị, Accessibility Floor (chỉ có "không làm mất ý nghĩa"))  
DESIGN đẩy việc kiểm tra sang EXPERIENCE, nhưng EXPERIENCE không định nghĩa hành vi nào. Người dùng có thể chọn màu trượt 4.5:1 cho chữ số tiền ở chế độ sáng hoặc tối, hoặc chọn cùng một màu cho cả hai. WCAG 1.4.3 (AA); 1.4.1 (A).  
Fix: Trong S34: đưa một bộ cặp màu tuyển chọn, mỗi cặp có tông chữ và tông icon đạt 4.5:1 / 3:1 ở cả hai chế độ (như `income-text` / `income`); hoặc tự suy ra tông chữ để đạt 4.5:1; chặn chọn cùng một màu cho cả hai; có "Khôi phục mặc định".

**[Rà soát khả năng tiếp cận]** — M-12 — Việc dấu tiếng Việt bị cắt trên line-height hẹp là giả định chưa được kiểm (§ DESIGN.md › Typography (`[ASSUMPTION]` ở `label-sm` 11/14, `currency-display` 32/38, eyebrow viết hoa `label-md` 12/16), pill với `padding: 2px 8px`)  
Dấu chồng trên chữ hoa ("Ở", "Ễ", "Ẩ", "Ộ") cần line-height khoảng 1.35–1.5; `currency-display` là 1.19 và `display-lg-mobile` là 1.29 với letter-spacing âm; eyebrow viết hoa ("CÒN LẠI KỲ NÀY") chồng dấu trên chữ hoa. Pill / chip với padding nhỏ cố định, `ClipRRect` hay `overflow: hidden` sẽ cắt dấu, càng nặng ở 200%. WCAG 1.4.4 (AA); 1.4.12 (AA, web); 1.3.1 (mất nghĩa khi dấu bị cắt — "Chi" thành "Chỉ").  
Fix: Nâng line-height của `label-sm` lên 16px, `label-md` lên 18px, `currency-display` lên 42px; bỏ viết hoa ở eyebrow cho tiếng Việt (hoặc thêm 2px padding trên); thêm quy tắc "không cắt dọc container chữ — chiều cao tăng theo nội dung"; thêm chuỗi kiểm thử ("Ở Ễ Ậ Ỗ Ữ Ỷ", "CHUYỂN KHOẢN NỘI BỘ") vào checklist nghiệm thu ở 100% và 200%.

**[Rà soát khả năng tiếp cận]** — M-13 — Khung cố định chiều cao ở 200% (top bar, bottom nav, pill, header bảng) (§ DESIGN.md › `top-app-bar` (`height: 64px`), `bottom-nav` (`height: 64px`, nhãn `label-sm`), `pending-pill`, `transfer-tag`, `private-fund-badge`, header của `book-table`)  
Ở 200%, nhãn tiếng Việt "Trang chủ" / "Báo cáo" (22px) không vừa ô nav rộng 78 dp và xuống dòng trong thanh cố định 64px; top bar phải chứa household-switcher ("Nhà Minh ▾") + chip vai trò ("Người ghi") ở 2×; pill "Chờ đồng bộ" nằm cạnh tiêu đề hàng đang xuống dòng. NFR-11 chỉ nêu ghi và báo cáo, nhưng các thanh này đóng khung cả hai. WCAG 1.4.4 (AA); 1.4.10 (AA, web).  
Fix: Thanh dùng `minHeight`, không dùng `height`; nhãn bottom-nav có thể giới hạn ở ~1.3× với nhãn đầy đủ trong semantics (cách làm của Material), và không cho phép fallback chỉ-icon + tooltip; top bar chuyển chip vai trò xuống dưới switcher khi không vừa; pill xuống một dòng riêng dưới tiêu đề.

**[Rà soát khả năng tiếp cận]** — M-14 — Chưa spec heading và landmark cho điều hướng bằng trình đọc màn hình (§ EXPERIENCE.md › Home, S16 Báo cáo, S14; Accessibility Floor)  
Home và Báo cáo là các màn dài, chia nhiều mục (thẻ Kỳ, Mẫu, Số dư, Gần đây; tóm tắt, biểu đồ, phân tách, ngân sách). Không có semantics heading, người dùng trình đọc màn hình phải vuốt qua từng mục. WCAG 1.3.1 (A); 2.4.6 (AA); 2.4.1 (A) trên web.  
Fix: Liệt kê heading bắt buộc theo từng màn (Home: "Kỳ này", "Ghi nhanh", "Mẫu giao dịch", "Số dư", "Giao dịch gần đây"; Báo cáo: tóm tắt, biểu đồ, phân tách, ngân sách) và đánh dấu là heading; header nhóm ngày trong Book là heading; desktop phơi bày các landmark navigation / main / complementary.

**[Rà soát chéo với PRD]** — M1 — DESIGN.md nói chuyển khoản không bao giờ tính vào tổng Thu/Chi, trái ngoại lệ FR-50 (§ Spine: DESIGN §Colors › bullet Transfer; §Do's and Don'ts dòng 3; chú thích summary-card "Internal transfers excluded"; EXPERIENCE §Voice and Tone, ví dụ "Nên" · PRD: §3 Chuyển khoản nội bộ; FR-50; FR-24; FR-25)  
PRD: "Không tính là Thu hay Chi, trừ một ngoại lệ: chuyển vào Tài khoản tiền đã bật Chuyển khoản tính như Chi được tính là Chi trong báo cáo (FR-50)." summary-card của EXPERIENCE đã dùng chú thích đúng ("…trừ Chuyển khoản tính như Chi"). DESIGN và ví dụ Voice nêu một quy tắc tuyệt đối mà developer sẽ thực thi, phá UJ-3 bước 9, nơi khoản chuyển bảo hiểm được tính là Chi.  
Fix: Trong DESIGN, sửa thành "không vào tổng Thu/Chi, trừ Chuyển khoản tính như Chi (FR-50)" và sửa mục Don't tương tự. Cho nhãn chuyển-khoản-tính-như-Chi một hình riêng (tag "Tính như Chi" của EXPERIENCE; thêm vào O-7). Làm ví dụ Voice khớp chú thích summary-card.

**[Rà soát chéo với PRD]** — M2 — Quy tắc ưu tiên Money Manager bị diễn đạt sai (§ Spine: EXPERIENCE §Foundation, dòng "Quy tắc ưu tiên"; mở đầu §Hành vi theo Money Manager · PRD: §0 "Quy tắc Money Manager" (mục 1–3); addendum §11 (Android 4.13.3))  
Spine ghi "khi logic khác nhau thì theo hành vi hiện tại của Money Manager, trừ các khác biệt có chủ đích PRD đã ghi". Như đang viết, spine cho Money Manager ghi đè mọi quy tắc PRD tường minh không được gắn nhãn "khác biệt có chủ đích" (ví dụ Trả góp là Chi vào ngày mua, quy tắc chữ số thập phân, thực thi phía máy chủ). Spine cũng nói "hành vi hiện tại" trong khi PRD ghim bản 4.13.3, và bỏ mục 3 (không quyết thay phần riêng của OurMoney). Story trích spine có thể mở lại các quy tắc PRD đã chốt.  
Fix: Chép nguyên văn thứ tự ba bước của PRD: PRD tường minh thắng → MM 4.13.3 lấp khoảng trống trong tính năng chung → không bao giờ áp cho Hộ, Vai trò, Quỹ riêng, Kế hoạch hay AI.

**[Rà soát chéo với PRD]** — M3 — UJ-2 vẫn mang ghi chú cũ "350+42" và UX-Q1 vẫn mở (§ Spine: EXPERIENCE Key Flows UJ-2 bước 4; §Câu hỏi mở UX-Q1 · PRD: UJ-2 Diễn biến; memlog dòng 75)  
Spine ghi "(PRD UJ-2 ghi `350+42`; theo quy tắc đơn vị đồng, chuỗi đó là 392 ₫ — §Câu hỏi mở UX-Q1.)", trong khi PRD đã sửa thành "gõ `350000+42000` … ô tự cộng và hiện 392.000 ₫". Người đọc spine thấy một mâu thuẫn với PRD không còn tồn tại. Bản thân các phím gõ đã khớp PRD.  
Fix: Xoá phần ngoặc ở UJ-2 bước 4. Đánh dấu UX-Q1 đã giải quyết (hoặc xoá), trích lần sửa PRD UJ-2.

**[Rà soát chéo với PRD]** — M4 — Cách hiển thị tạm của Thu/Chi âm phá quy ước dấu-theo-loại và câu chữ PRD (§ Spine: EXPERIENCE UX-Q3; HV-5; §Accessibility Floor ("Thu/Chi luôn có dấu +/−"); DESIGN O-7 · PRD: FR-14 (Số tiền âm); §0)  
Spine ghi "Chi âm hiện `+25.000 ₫` màu chữ `{colors.income-text}` trong Danh mục Chi của nó `[ASSUMPTION]`"; PRD ghi "ví dụ Chi −25.000đ làm giảm tổng Chi của Danh mục đó … (Theo Money Manager.)". Spine dùng dấu + và màu thu để chỉ Thu, và gọi đó là dấu hiệu không-phải-màu (cho trợ năng). Khoản hoàn tiền hiện "+25.000 ₫" màu xanh thu sẽ được hiểu là Thu, cả trên màn và qua trình đọc màn hình. PRD gọi nó là "Chi −25.000đ", và quy tắc MM nói chép cách hiển thị của Money Manager, không tự chế.  
Fix: Mặc định theo PRD/MM: hiện hàng như một khoản Chi có giá trị âm. Chọn một định dạng và áp mọi nơi (ví dụ hàng Chi với "−25.000 ₫" và nhãn "Hoàn tiền", hoặc đúng như MM 4.13.3 hiện, cần kiểm trên máy của gia đình). Trình đọc màn hình nói "chi âm" / "hoàn tiền". Chỉ giữ UX-Q3 mở cho việc xác minh MM.

**[Rà soát chéo với PRD]** — M5 — Quyền sửa và xoá giao dịch liên quan tới Quỹ riêng của người khác chưa spec ở S12 (§ Spine: EXPERIENCE §State Patterns (dòng vai trò); S12; HV-17; bảng §Quyền riêng tư · PRD: FR-13 (bullet Q15); FR-5)  
PRD: chủ Quỹ ghi, sửa, xoá mọi Giao dịch có Quỹ riêng của mình; thành viên khác có thể ghi Chuyển khoản vào và sửa hoặc xoá Chuyển khoản do chính mình tạo, không ghi được Chuyển khoản ra. HV-17 chỉ phủ người tạo chuyển khoản vào. Hai trường hợp chưa spec. Một: chuyển khoản RA khỏi Quỹ riêng của Lan (do Lan tạo) mà Minh thấy được — Minh là Chủ hộ, sửa được mọi giao dịch ở chỗ khác, nhưng ở đây S12 không được cho anh sửa, xoá hay sao chép; sao chép có quy tắc (FR-51), sửa và xoá thì không. Hai: chủ Quỹ (Lan) sửa hoặc xoá được chuyển khoản VÀO Quỹ của mình do Minh tạo; HV-17 không nói. Thiếu điều này, story sẽ hoặc hiện cho Chủ hộ những hành động máy chủ từ chối, hoặc giấu hành động khỏi chủ Quỹ.  
Fix: Thêm một dòng vào bảng quyền riêng tư hoặc State Patterns: "Hành động S12 trên chuyển khoản chạm Quỹ riêng của thành viên khác". Người tạo chuyển khoản vào: sửa và xoá, đích khoá ở "Quỹ riêng". Bất kỳ ai khác, kể cả Chủ hộ: chỉ đọc, hành động bị ẩn, có nêu lý do. Chủ Quỹ: toàn quyền trên mọi giao dịch của Quỹ.

**[Rà soát chéo với PRD]** — M6 — Các kiểu widget Android còn để mở, dù PRD giao quyết định đó cho UX (§ Spine: EXPERIENCE HV-14 (dòng "Ghi nhanh"); UX-Q10; S38/S39; DESIGN không có component widget (O-7) · PRD: FR-22 (P1, Android); §9.1)  
PRD ghi `[ASSUMPTION: các kiểu widget cụ thể do UX chốt theo 3 kiểu widget của Money Manager]`; spine chỉ ghi "Bộ kiểu widget cụ thể: §Câu hỏi mở UX-Q10." Widget là mục tương đương P1 mà SM-1 phụ thuộc, và PRD giao tường minh bộ kiểu và kích thước cho UX. Để mở là để một epic không có spec: kích thước, những nút nào, Mẫu hiện thế nào, điều khiển độ trong suốt.  
Fix: Đóng UX-Q10 bằng cách liệt kê ba kiểu widget của Money Manager 4.13.3 và ánh xạ mỗi kiểu tới S38/S39 (nội dung, kích thước, vùng chạm, trạng thái khoá, trạng thái Viewer). Thêm một mục widget tối thiểu vào DESIGN, hoặc nói rõ nó dùng bề mặt widget của hệ thống với token có sẵn.

**[Rà soát chéo với PRD]** — M7 — Đường đăng nhập email/mật khẩu của FR-1 không có bề mặt (§ Spine: EXPERIENCE S1 (Đăng nhập → chỉ UJ-1); UJ-1 bước 1 (Google) · PRD: FR-1; §4.1)  
PRD: "Người dùng có thể đăng nhập bằng Google hoặc email/mật khẩu". Chỉ đăng nhập Google được đi qua. Đăng ký email, xác minh email (nếu có), quên mật khẩu, và trạng thái sai mật khẩu hoặc tài khoản bị khoá đều vắng. Lan, hay bất kỳ người dùng không có Google nào, cũng sẽ tới S4 và S8 theo đường này. Trang xoá công khai (S8) cũng cần đăng nhập cho người đã gỡ app.  
Fix: Thêm bảng hành vi ngắn cho S1: các lựa chọn; đăng ký email; quên mật khẩu (link qua email); trạng thái lỗi; S4 và S8 đến đâu sau khi đăng nhập. Đặt các lựa chọn PRD chưa chốt (xác minh) dưới `[ASSUMPTION]`.

**[Rà soát chéo với PRD]** — M8 — Không có bề mặt để khai báo lại kế hoạch Trả góp đang chạy cho một khoản Chi đã nhập (§ Spine: EXPERIENCE HV-20 ("Trả góp đang chạy (S27 — nhập n và số phần đã trả)"); HV-1 (chỉ tạo Trả góp lúc ghi ở S11) · PRD: FR-30; FR-53; UJ-3 ("đã trả 3/6"))  
HV-20 link tới S27, nhưng cả S27 lẫn HV-1 đều không định nghĩa cách gắn kế hoạch vào một khoản Chi ĐÃ CÓ: chọn giao dịch, nhập n, và "đã trả" liên quan gì tới quy tắc FR-53 rằng x/n được suy ra từ các kỳ sao kê đã đóng. Cao trào của UJ-3 (số phải trả của thẻ khớp sao kê) phụ thuộc vào điều này cho khoản trả góp tủ lạnh hiện có của gia đình.  
Fix: Thêm dòng HV-1 "Gắn Trả góp cho khoản Chi đã có". Điểm vào: S12 của khoản Chi trên thẻ tín dụng, và link ở HV-20. Trường: n, cộng số phần đã trả — hoặc tính sẵn từ ngày mua và ngày sao kê và sửa được, hoặc nhập trực tiếp. Báo cho PM về xung đột với cách suy của FR-53.

**[Rà soát chéo với PRD]** — M9 — Cảnh báo chưa đồng bộ lâu trên Safari iPhone vẫn mở (rủi ro mất dữ liệu) (§ Spine: EXPERIENCE §Đồng bộ & offline (dòng "Safari iPhone"); placement K; UX-Q6 · PRD: addendum §10 (Lưu trữ offline); NFR-1; §11 (rủi ro iPhone trên web))  
Addendum: "app nên cảnh báo khi còn Giao dịch chưa đồng bộ lâu." Placement K chỉ hiện một gợi ý một lần. Nếu Safari xoá IndexedDB khi một giao dịch còn chưa đồng bộ, app vi phạm NFR-1, và Lan là người dùng SM-1 trên nền tảng này. Điều kiện kích hoạt, ngưỡng thời gian và bề mặt đều chưa định nghĩa.  
Fix: Đóng UX-Q6 bằng một quy tắc cụ thể, ví dụ: giao dịch chờ ít nhất N giờ trên Safari (chưa cài vào màn hình chính) nâng dòng chờ ở Home thành banner kiểu lỗi với "Mở khi có mạng để đồng bộ" và gợi ý thêm vào màn hình chính. Đánh dấu N là `[ASSUMPTION]`.

**[Rà soát chéo với PRD]** — M10 — Phí chuyển khoản: cách hiện trên hàng và Danh mục của phí chưa định nghĩa (§ Spine: EXPERIENCE S11 ("phí + tỷ giá + số tiền đích (tab Chuyển khoản)"); `{components.transaction-row}`; DESIGN O-7 · PRD: FR-14 (Phí chuyển khoản); FR-24; UJ-3)  
PRD ghi `[ASSUMPTION: khoản phí vào Danh mục Chi "Phí" có sẵn trong bộ mặc định, đổi được]`. Phí là một khoản Chi riêng của tài khoản nguồn, nên nó làm thay đổi tổng Book, thẻ theo tài khoản S14 và Báo cáo. Spine không nói nó hiện như một hàng Chi riêng, một dòng phụ trên hàng chuyển khoản, hay cả hai. Cũng không nói đổi Danh mục của phí ở đâu, dù PRD nói "đổi được". UJ-3 bước 5 phụ thuộc vào việc Minh thấy phí 3.300 ₫.  
Fix: Quyết cách hiện trên hàng, ví dụ hàng chuyển khoản có dòng phụ "+ phí 3.300 ₫", cộng một hàng Chi "Phí" liên kết mở chuyển khoản cha. Đưa Danh mục của phí vào S11 như một trường thu gọn cạnh số tiền phí. Nêu rõ sửa hoặc xoá đi theo chuyển khoản (FR-14).

### Low (38)

**[Flow coverage]** — Ngoại lệ duy nhất của UJ-1 là về ánh xạ Danh mục (§ EXPERIENCE §Key Flows › UJ-1)  
Không phủ file không đọc được hoặc sai định dạng, hay mất mạng giữa lúc nhập. HV-2 nói nhập cần mạng (`[ASSUMPTION]`), nhưng luồng không thể hiện nhịp đó.  
Fix: Thêm một dòng ngoại lệ trỏ tới §State › Lỗi nhập file và nút nhập bị tắt khi offline.

**[Token completeness]** — Tầng elevation 2 có ba giá trị khác nhau (§ DESIGN §Elevation & Depth vs frontmatter)  
Bảng elevation ghi `0 8px 24px rgba(15,118,110,0.16), …`, nhưng frontmatter dùng 0.28 (`button-primary`) và 0.32 (`fab-record`).  
Fix: Một token tier-2 duy nhất.

**[Token completeness]** — 12 vai màu tối, gồm toàn bộ bộ error, là `[ASSUMPTION]` (§ DESIGN frontmatter; §Colors › Sáng và tối)  
Đã được theo dõi ở O-1, nhưng điều kiện ký duyệt ("khi render màn tối đầu tiên") không có người chịu trách nhiệm.  
Fix: Gán người chịu trách nhiệm cho việc ký duyệt O-1.

**[Component coverage]** — Thiếu biến thể bottom-nav cho Viewer; top-app-bar và toggle-switch không có dòng hành vi (§ DESIGN `bottom-nav`; EXPERIENCE §Component Patterns)  
Trong EXPERIENCE, Viewer thấy `bottom-nav` 4 khe không có [+] (`[ASSUMPTION]`), nhưng DESIGN ghi "5 khe". `top-app-bar` (chứa chip vai trò) và `toggle-switch` (xác nhận khi bật, trạng thái theo phiên) không có dòng trong §Component Patterns, nên hành vi của chúng rải rác ở IA và HV-3/9/13/18.  
Fix: Thêm biến thể Viewer vào DESIGN, và thêm hai dòng đó vào Component Patterns.

**[State coverage]** — S1, S3, S4 chưa có hành vi offline; S8 không có trạng thái lỗi (§ EXPERIENCE §State Patterns)  
S1, S3 và S4 cần mạng (đăng nhập, tạo Hộ, nhận lời mời) nhưng hành vi offline chưa định nghĩa; chỉ có trường hợp web mở lần đầu. S8 (trang xoá tài khoản công khai) không có trạng thái lỗi. Trạng thái focus trên desktop là quy tắc hành vi không có token hình (xem mục Token completeness).  
Fix: Thêm dòng offline cho S1/S3/S4 và trạng thái lỗi cho S8.

**[Visual reference coverage]** — `stitch/html/` chỉ được nhắc ở dạng thư mục; `mock-fix-brief` được trích mà không có link (§ EXPERIENCE L118, §Voice and Tone, §Đồng bộ)  
`stitch/html/` (4 file) chỉ được tham chiếu như một thư mục (EXPERIENCE L118) và hoàn toàn không có trong DESIGN. `mock-fix-brief` được trích theo tên ở hai chỗ mà không có link.  
Fix: Link `.working/mock-fix-brief.md`, và liệt kê hoặc chính thức loại bỏ các file `stitch/html`.

**[Visual reference coverage]** — Tham chiếu được gom thành danh sách, không đặt inline nơi chúng minh hoạ (§ EXPERIENCE Key Flows UJ-2, UJ-3; DESIGN §Components)  
Key Flows UJ-2 và UJ-3 không link mock-02 và mock-05, và các gạch đầu dòng component trong DESIGN trích "mock 01/03/05" theo số, không có link.  
Fix: Khi làm lại mock, link từng mock tại component hoặc bước luồng mà nó minh hoạ.

**[Visual reference coverage]** — "Spine thắng mock" được nói nhiều lần (§ DESIGN L399, L553, dòng Do's; EXPERIENCE L15, L118)  
Câu này xuất hiện ba lần trong DESIGN và hai lần trong EXPERIENCE.  
Fix: Nói một lần mỗi spine.

**[Bloat & overspecification]** — Văn xuôi DESIGN §Components nhắc lại giá trị YAML (§ DESIGN §Components)  
Văn xuôi lặp lại giá trị frontmatter gần như một-một.  
Fix: Giữ văn xuôi cho ý đồ, biến thể và điều cấm; để giá trị cho frontmatter.

**[Bloat & overspecification]** — Một số padding component lệch thang spacing 4/8/16/24/32 (§ DESIGN frontmatter `components`)  
`2px 8px`, `6px 12px`, `10px 16px`, `12px 12px` và `period-selector.padding: 6px`.  
Fix: Đưa về token của thang, hoặc thêm `space-2xs` và `space-sm-md` vào thang.

**[Bloat & overspecification]** — Một số bảng HV nhắc lại quy tắc PRD (§ EXPERIENCE HV-1, HV-4, bảng Quỹ riêng)  
Mục này tự nói chỉ ghi điểm vào và phản hồi UI, nhưng HV-4 nhắc lại việc tính lại tỷ giá và số tiền (FR-11), HV-1 nhắc lại quy tắc phần dư (FR-53), và một phần bảng Quỹ riêng nhắc lại FR-13.  
Fix: Trích FR và chỉ giữ hệ quả lên UI.

**[Inheritance discipline]** — Nhãn thẻ tóm tắt theo tài khoản lệch nhau (§ DESIGN `summary-card`; EXPERIENCE §Component Patterns summary-card, UJ-3 bước 2)  
DESIGN ghi "Transfers out", EXPERIENCE ghi "Chuyển khoản ra/vào".  
Fix: Dùng một bộ nhãn.

**[Inheritance discipline]** — Nhãn vai tiếng Anh "Recorder" không khớp PRD (§ EXPERIENCE bảng thuật ngữ)  
"Recorder" lấy từ memlog, còn phần ngoặc ở PRD §3 ghi "(editor)".  
Fix: Ghi chú sự khác biệt có chủ đích một lần trong bảng thuật ngữ, hoặc thống nhất.

**[Shape fit]** — EXPERIENCE §Component Patterns trộn bề mặt với component (§ EXPERIENCE §Component Patterns › S11)  
Dòng "S11 Form Giao dịch" là một đoạn văn đặc, không có tên component.  
Fix: Chuyển thứ tự trường và quy tắc của S11 thành một spec bề mặt ngắn dưới IA hoặc Interaction, và giữ bảng chỉ cho component.

**[Rà soát khả năng tiếp cận]** — L-01 — Chữ meta `outline` không có dư địa (§ DESIGN.md › bảng tương phản, O-2)  
4.27:1 trên `surface` (trượt), 4.502:1 trên trắng (đạt với dư 0.002), 4.08:1 nếu meta nằm trên `surface-container-low`. Biện pháp giảm nhẹ đã được đề xuất nhưng chưa áp dụng. WCAG 1.4.3 (AA).  
Fix: Đóng O-2 bằng `{colors.on-surface-variant}` (8.86:1) cho chữ meta; giữ `outline` chỉ cho viền.

**[Rà soát khả năng tiếp cận]** — L-02 — Ranh giới ô nhập không nhận diện được (§ DESIGN.md › `amount-input` (`surface-container-low` trên `surface`, 1.05:1); không có component text-field)  
Ô văn bản ở S11/S25/S15 không có token ranh giới; với người thị lực kém, khối số tiền không hiện ra như một ô nhập. WCAG 1.4.11 (AA).  
Fix: Thêm component `text-field` với viền 1px `{colors.outline}` (4.50:1) hoặc gạch dưới kiểu M3; trạng thái focus 2px `{colors.primary}`; trạng thái lỗi `{colors.error}` + icon + chữ.

**[Rà soát khả năng tiếp cận]** — L-03 — Ngôn ngữ của từng phần khi trộn Việt / Anh và dữ liệu người dùng (§ EXPERIENCE.md › Foundation (UI tiếng Anh có thể fallback về chuỗi tiếng Việt), Voice and Tone (dữ liệu người dùng không bao giờ được dịch))  
Người dùng UI tiếng Anh nghe chuỗi fallback tiếng Việt và tên Danh mục bằng giọng tiếng Anh (và ngược lại), không thể hiểu được. WCAG 3.1.1 (A); 3.1.2 (AA).  
Fix: Chuỗi fallback mang locale `vi` trong semantics / `lang`; dữ liệu người dùng để theo locale UI (giới hạn chấp nhận) — và nói rõ điều đó.

**[Rà soát khả năng tiếp cận]** — L-04 — Câu đọc cho Quỹ riêng chưa đủ (§ EXPERIENCE.md › Accessibility Floor ("Quỹ riêng, ẩn"), `private-fund-badge` (góc nhìn chủ Quỹ), bộ chọn đích HV-17, UX-Q11, chú thích summary-card)  
Câu đọc cho người khác đã định nghĩa; góc nhìn chủ Quỹ ("chỉ bạn thấy"), mục chọn "Quỹ riêng · Lan" và hai Quỹ riêng của cùng một người (UX-Q11) thì chưa; chú thích "Không gồm Quỹ riêng của người khác" không gắn với con số mà nó bổ nghĩa. WCAG 1.3.1 (A); 2.4.6 (AA).  
Fix: Chủ Quỹ: "[tên Quỹ], Quỹ riêng, chỉ bạn thấy"; bộ chọn: "Quỹ riêng của Lan, ẩn tên và số dư"; icon khoá là trang trí (loại khỏi semantics); semantics của con số tóm tắt gồm cả chú thích ("… không gồm Quỹ riêng của người khác").

**[Rà soát khả năng tiếp cận]** — L-05 — Control bị tắt không phơi bày lý do (§ EXPERIENCE.md › ⇄ tắt khi đích là Quỹ riêng, checkbox hàng loạt bị tắt (FR-52), Nhập khi offline, toggle thông báo trên web iPhone, nút Lưu bị tắt)  
Lý do được hiện bằng hình ("có lý do") nhưng widget bị tắt thường bị bỏ qua khi di chuyển focus, nên người dùng bàn phím / trình đọc màn hình không bao giờ tới được lý do. WCAG 1.3.1 (A); 3.3.2 (A).  
Fix: Control bị tắt vẫn focus được (hoặc chữ lý do đứng ngay trước nó theo thứ tự đọc) và phơi bày lý do dưới dạng semantics hint.

**[Rà soát khả năng tiếp cận]** — L-06 — Chuyển động và rung phản hồi chỉ có một câu (§ EXPERIENCE.md › Accessibility Floor (Giảm chuyển động); DESIGN.md › Elevation (thu nhỏ khi nhấn 0.95–0.98); State (skeleton `[ASSUMPTION]`); icon `sync` của `pending-pill`)  
Chưa định nghĩa: icon sync có xoay không, shimmer của skeleton, chuyển cảnh sheet / side panel, và rung khi bấm keypad / Lưu (và rung có theo cài đặt hệ thống không). WCAG 2.3.3 (AAA, mục tiêu); 2.2.2 (A) cho shimmer > 5 s.  
Fix: Liệt kê các hoạt ảnh và phương án khi giảm chuyển động (icon sync tĩnh, skeleton tĩnh, cross-fade thay cho trượt); rung chỉ là bổ sung, theo cài đặt "phản hồi chạm" của hệ thống, không bao giờ là xác nhận duy nhất.

**[Rà soát khả năng tiếp cận]** — L-07 — Nhãn 11px (O-6) (§ DESIGN.md › `label-sm`, O-6 (nhãn bottom-nav, chip, pill, header bảng))  
11px là cỡ nhãn nhỏ nhất của M3; ở 100% khó đọc với thành viên lớn tuổi trong gia đình, và nó gánh cả header bảng và chip, không chỉ huy hiệu. Không phải lỗi WCAG; là vấn đề dễ đọc / chuẩn nền tảng.  
Fix: Đóng O-6 với `label-md` 12px cho nhãn bottom-nav, chip và header bảng; giữ 11px chỉ cho pill.

**[Rà soát khả năng tiếp cận]** — L-08 — Chưa nêu hướng màn hình (§ EXPERIENCE.md › Responsive & Platform)  
Không có gì nói app Android / PWA hỗ trợ màn ngang; khoá dọc gây hại cho người dùng thiết bị gắn cố định và máy gập. WCAG 1.3.4 (AA).  
Fix: "Hỗ trợ cả dọc và ngang; S11 ở ngang: bàn phím số bên phải, trường bên trái."

**[Rà soát khả năng tiếp cận]** — L-09 — Form chưa lưu bị bỏ khi nhấn Esc / Back mà không xác nhận (§ EXPERIENCE.md › Interaction › Desktop (Esc = đóng form), Chọn nhiều (Back thoát))  
Người dùng bàn phím nhấn Esc để đóng một dropdown trong form có thể mất bản ghi đã gõ. WCAG 3.3.4 (AA, suy rộng); 2.1.1.  
Fix: Esc đóng popup trong cùng trước; đóng S11 khi còn dữ liệu chưa lưu thì hỏi "Bỏ Giao dịch này?" hoặc giữ bản nháp.

**[Rà soát khả năng tiếp cận]** — L-10 — Thanh trong suốt và forced-colours (§ DESIGN.md › `top-app-bar` (85% + blur), `bottom-nav` (90% + blur))  
Tương phản trên nội dung cuộn qua vẫn ≥ 4.5:1 ở các độ mờ này (đã kiểm), nhưng cài đặt OS "Giảm độ trong suốt" / tương phản cao không được tôn trọng. Chuẩn nền tảng; dư địa cho 1.4.3.  
Fix: Khi OS yêu cầu giảm trong suốt hoặc tương phản cao, các thanh thành `{colors.surface}` đục hoàn toàn.

**[Rà soát chéo với PRD]** — L1 — Không có bề mặt để tham gia bằng mã mời (§ Spine: EXPERIENCE S4 "Nhận Lời mời (deep link)"; S21 hiện "link + mã" · PRD: FR-4)  
Mã được tạo ra nhưng không có chỗ nào để gõ nó vào (ví dụ từ bộ chuyển Hộ, "Tham gia Hộ bằng mã").  
Fix: Thêm điểm vào nhập mã ở S9 (bộ chuyển Hộ), cạnh "Tạo Hộ mới", dẫn tới cùng các trạng thái của S4.

**[Rà soát chéo với PRD]** — L2 — Chưa spec thiết lập PIN và ngôn ngữ mặc định lần đầu (§ Spine: EXPERIENCE S6, S34 (Bảo mật); Foundation (ngôn ngữ) · PRD: FR-2; FR-43)  
PRD FR-43 (P1): lần đầu mở app, ngôn ngữ mặc định theo ngôn ngữ thiết bị; ngôn ngữ thiết bị chưa hỗ trợ thì mặc định tiếng Việt. Spine không có dòng nào cho việc này, cũng không có trạng thái thiết lập PIN.  
Fix: Thêm một dòng State cho thiết lập PIN (nhập, xác nhận, chọn thời gian khoá lại, bật sinh trắc học) và một dòng Foundation cho quy tắc ngôn ngữ lần đầu.

**[Rà soát chéo với PRD]** — L3 — Không có điểm vào để bỏ ẩn Tài khoản tiền hay bỏ lưu trữ Quỹ (§ Spine: EXPERIENCE HV-15 (Ẩn), State "Quỹ đã lưu trữ" · PRD: FR-7 (Ẩn); FR-13 (Lưu trữ Quỹ, bỏ lưu trữ))  
Spine nói mục bị ẩn hoặc lưu trữ rời khỏi bộ chọn, nhưng không nói Chủ hộ hoặc chủ Quỹ tìm chúng ở đâu để hoàn tác.  
Fix: Thêm nhóm thu gọn "Đã ẩn / Đã lưu trữ" ở cuối S24 và S29, cạnh điểm vào S28.

**[Rà soát chéo với PRD]** — L4 — Chi tiết xoá tài khoản: đường menu và nhãn "Thành viên cũ" (§ Spine: EXPERIENCE S34; HV-21; `{components.transaction-row}` · PRD: FR-31)  
PRD đặt chức năng ở "Cài đặt → Tài khoản" và đổi tên Người tạo thành "Thành viên cũ"; spine liệt kê Sign out và Delete account trong S34 mà không có mục "Tài khoản", và transaction-row không có quy tắc nhãn này.  
Fix: Gom Đăng xuất và Xoá tài khoản dưới mục "Tài khoản" trong S34 cho khớp đường đi của PRD, giữ trong 3 lần chạm. Thêm vào quy tắc transaction-row rằng Người tạo hiện "Thành viên cũ" với người dùng đã xoá tài khoản (còn thành viên đã rời Hộ giữ tên, FR-6).

**[Rà soát chéo với PRD]** — L5 — Chú thích "không gồm Quỹ riêng của người khác" phụ thuộc vào việc biết các Quỹ đó tồn tại (§ Spine: EXPERIENCE §Quyền riêng tư, đoạn cuối · PRD: FR-13; addendum §4)  
Spine ghi "Chú thích chỉ hiện khi Hộ có ít nhất một Quỹ riêng của người khác `[ASSUMPTION]`". Hiện có điều kiện đòi client của người xem biết Quỹ riêng của thành viên khác tồn tại — điều mà thiết kế phía máy chủ trong addendum cố giữ kín. PRD không yêu cầu chú thích có điều kiện.  
Fix: Luôn hiện chú thích trên các thẻ tóm tắt FR-13 nêu, hoặc chỉ gắn với dữ liệu người xem đã thấy được (ví dụ có ít nhất một chuyển khoản hiện nhãn "Quỹ riêng").

**[Rà soát chéo với PRD]** — L6 — Chuyển khoản định kỳ và Mẫu nhắm vào Quỹ riêng của thành viên khác chưa định nghĩa (§ Spine: EXPERIENCE §Quyền riêng tư dòng "Mẫu, gợi ý ghi chú, Recurring"; HV-17 · PRD: FR-13; Q15)  
Minh có thể đặt khoản trợ cấp hằng tháng vào Quỹ riêng của Lan. Theo spine, Minh sẽ không thấy quy tắc của chính mình, và chỉ máy của Lan sinh ra giao dịch. Cần PM quyết.  
Fix: Thêm một câu hỏi mở, và hoặc chặn đích Quỹ riêng ở S31/S32 với người không phải chủ, hoặc định nghĩa hành vi.

**[Rà soát chéo với PRD]** — L7 — DESIGN.md dùng "Net" thay cho "Còn lại" (§ Spine: DESIGN §Colors, §Typography, summary-card · PRD: §3 / FR-25)  
DESIGN dùng "Net" ở bullet Jade, dòng Currency và "Net this Period"; PRD dùng "Còn lại", và EXPERIENCE đã gọi *Net* là lệch thuật ngữ (*Remaining*).  
Fix: Thay "Net" bằng "Còn lại" / *Remaining* trong DESIGN.

**[Rà soát chéo với PRD]** — L8 — summary-card theo tài khoản trong DESIGN chỉ có "Transfers out" (§ Spine: DESIGN summary-card · PRD: FR-7)  
Công thức FR-7 là "± Chuyển khoản nội bộ"; EXPERIENCE ghi "Chuyển khoản ra/vào". Thiếu "Transfers in", thẻ không cộng ra đúng với tài khoản nhận chuyển khoản, phá phép đối chiếu bằng mắt của UJ-3.  
Fix: Dùng "Transfers in / Transfers out" (hoặc một dòng "Transfers" có dấu) cho khớp EXPERIENCE.

**[Rà soát chéo với PRD]** — L9 — Nhãn vai "Recorder" không khớp id vai tiếng Anh "editor" của PRD (§ Spine: EXPERIENCE bảng thuật ngữ; DESIGN · PRD: §3 "Người ghi (editor)")  
Hai tên tiếng Anh cho cùng một vai; story có thể bịa ra tên thứ ba.  
Fix: Giữ "Recorder" làm nhãn UI tiếng Anh nếu người dùng thích (giả định trong memlog), nhưng ghi rằng id vai trong code và API là `editor` theo PRD.

**[Rà soát chéo với PRD]** — L10 — "Thông báo đẩy là P2" không chính xác (§ Spine: EXPERIENCE §Interaction › "Không dùng" · PRD: FR-56 (P1); FR-28/29 (P2))  
Spine ghi "thông báo chuông trong app (thông báo đẩy là P2)", nhưng FR-56 là P1 (trên web là thông báo đẩy từ máy chủ); chỉ FR-28/29 là P2.  
Fix: Sửa thành "nhắc Giao dịch định kỳ và cảnh báo Ngân sách là P2 (FR-28, FR-29)".

**[Rà soát chéo với PRD]** — L11 — DESIGN trích sai mục PRD cho màu Thu/Chi do người dùng chọn (§ Spine: DESIGN §Colors phần mở đầu và quy tắc tương phản · PRD: FR-25 (§4.7))  
DESIGN ghi "PRD … (§4.5)" và "(PRD §4.5)".  
Fix: Trích FR-25.

**[Rà soát chéo với PRD]** — L12 — Phạm vi của toggle loại trừ Giao dịch điều chỉnh chưa spec (§ Spine: EXPERIENCE HV-18, dòng "Báo cáo" · PRD: FR-8; FR-26)  
Toggle nằm ở Báo cáo, mặc định tắt, theo phiên; chưa nói nó có ảnh hưởng số thực tế của Ngân sách trong Báo cáo, Book › Tổng kết, thẻ Kỳ ở Home và widget hay không.  
Fix: Nêu rõ phạm vi. Đề xuất: chỉ Báo cáo và Ngân sách, với trạng thái toggle hiện trong chú thích.

**[Rà soát chéo với PRD]** — L13 — Nội dung phân tách theo Quỹ và cách hiện thẻ ghi nợ chưa đủ spec (§ Spine: EXPERIENCE S16 tab Quỹ; HV-15 (thẻ ghi nợ ở S24/S25); hàng định kỳ có ngày tương lai · PRD: FR-24; FR-7; FR-17)  
FR-24 yêu cầu báo cáo theo Quỹ có Thu, Chi của từng Quỹ cùng tiền nạp vào, rút ra; FR-7: thẻ ghi nợ trừ vào tài khoản liên kết; FR-17: hiện trước như Giao dịch có ngày trong tương lai. Spine chưa spec các điểm này.  
Fix: Nêu tab Quỹ có bốn cột (Thu, Chi, Nạp, Rút). Nói thẻ ghi nợ hiện ở S24 thế nào (không có số dư riêng, hay hiện số dư liên kết) và cách hiện hàng có ngày tương lai (thêm vào DESIGN O-7).

**[Rà soát chéo với PRD]** — L14 — Không nhất quán giữa hai file spine (§ Spine: EXPERIENCE vs DESIGN (transaction-row, private-fund-badge, breakpoint) · PRD: không áp dụng)  
(a) Thứ tự dòng của transaction-row: EXPERIENCE "Dòng 1: … "Nguồn → Đích" với Chuyển khoản; Dòng 2: ghi chú" vs DESIGN "tiêu đề "Internal transfer" + transfer-tag, dòng 2 "Nguồn → Đích"". (b) Phạm vi của private-fund-badge: EXPERIENCE dùng cả cho Quỹ riêng của chính chủ (có tên), DESIGN nói không tên và chỉ trên Quỹ của người khác. (c) Breakpoint: DESIGN "Mobile (< 640px)", account-card "ba cột từ 640px" vs EXPERIENCE 600 / 840 dp.  
Fix: Chọn một quy tắc cho mỗi điểm và áp ở cả hai file. Với (b), thêm biến thể `owner` cho private-fund-badge trong DESIGN.

## Mechanical notes

- **Frontmatter:** cả hai spine có title, status (`draft`), created, updated và sources; DESIGN có thêm name và description. Cả hai đường dẫn `sources` đều resolve.
- **Token:** 29 màu sáng và 29 màu `-dark`, tất cả là hex, không twin mồ côi. Tất cả 54 tham chiếu `{…}` trong DESIGN và 33 trong EXPERIENCE resolve sang khoá frontmatter. Giá trị thô `rgba(…)`, `#E2E7FF` và `linear-gradient` nằm trong `components` (xem Token completeness).
- **Tên không nhất quán:** Net vs Còn lại/Remaining; Transfers out vs Chuyển khoản ra/vào; Recorder vs "editor" của PRD; `private-fund-badge` "không tên" (DESIGN) vs biến thể chủ Quỹ có tên (EXPERIENCE); `bottom-nav` 5 khe vs 4 khe của Viewer.
- **Tham chiếu chéo gãy hoặc đã cũ:** DESIGN "PRD §4.5" phải là FR-25 (§4.7). EXPERIENCE UJ-2 bước 4 và UX-Q1 đã bị lần sửa PRD thay thế. `mock-fix-brief` được trích mà không có đường dẫn.
- **Đánh số:** DESIGN dùng O-1…O-9 và EXPERIENCE dùng UX-Q1…Q17, một số mục trùng nhau: O-3 với UX-Q17 (biểu đồ), O-5 với UX-Q16 (breakpoint), O-9 với UX-Q2 (mock). Liên kết chéo các cặp trùng để người dùng spine đóng chúng một lần.
- **Mermaid:** không dùng.
- **Ngoài phạm vi (đã biết):** mock 01–05 vẫn mang trường, chip và cột Quỹ, "Emergency fund", và các hàng Quỹ riêng kiểu cũ (O-9 / UX-Q2). Đã lên lịch làm lại và không được tính ở trên.

## Reviewer files

Ba file dưới đây đã gộp vào báo cáo này và đã xóa khỏi repo ngày 27/11/2026 (còn trong lịch sử git).

- `review-rubric.md`
- `review-accessibility.md`
- `review-prd-crosscheck.md`
