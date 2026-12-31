---
title: OurMoney — EXPERIENCE
status: final
created: 2026-11-24
updated: 2026-12-13
sources:
  - ../../prds/prd-our-money-management-2026-11-24/prd.md
  - ../../prds/prd-our-money-management-2026-11-24/addendum.md
---

# OurMoney — Experience Spine

Spine này nói app **hành xử** thế nào: cấu trúc màn, trạng thái, tương tác, quyền riêng tư, hành trình. Nội dung sản phẩm (quy tắc tính, quyền theo Vai trò, phạm vi P1) nằm ở PRD và chỉ được tham chiếu bằng mã FR/CR/UJ. `DESIGN.md` giữ hình thức (token màu, chữ, thành phần); spine này gọi token bằng tên `{path.to.token}`.

**Mockup.** Chín màn chính đã duyệt nằm ở `mockups/key-*.html` và được link tại đúng bề mặt, luồng bên dưới; ~31 bề mặt còn lại làm từ bảng trong spine. **Spine thắng mockup khi có mâu thuẫn.** Mockup dùng dữ liệu mẫu tiếng Anh cho dễ đọc; dữ liệu người dùng (tên Quỹ, Danh mục, ghi chú) không bao giờ được dịch (FR-44). Lịch sử (bản nháp Stitch, mock cũ 01–05, file nhập) đã xóa khỏi repo ngày 27/11/2026, còn trong lịch sử git.

Ký hiệu: `[ASSUMPTION]` = chưa có quyết định trong memlog, PRD hay file đối chiếu Money Manager (MM); mọi `[ASSUMPTION]` và UX-Q có owner và điều kiện xem lại ở §Sổ giả định (cuối file). Bề mặt S1–S40 gộp từ các dòng khả năng trong [ia-closure-v2.md](.working/ia-closure-v2.md); chữ cái A–M là quyết định vị trí trong `.memlog.md`.

## Foundation

| Mục | Quyết định | Nguồn |
|---|---|---|
| Nền tảng P1 | Một bộ mã Flutter cho **app Android** và **bản web PWA** (điện thoại một cột + máy tính có sidebar). App iOS từ P3; người dùng iPhone ở P1–P2 dùng bản web trên Safari. | addendum §1, PRD §9.1, FR-21, NFR-3 |
| Hệ UI | Material 3 qua thư viện `material` của Flutter, theme theo token DESIGN.md; spine chỉ ghi phần hành vi khác mặc định Material. (Vương chốt 25/11/2026, đóng UX-Q15.) | addendum §1 |
| Nhận diện hình ảnh | `DESIGN.md`. Spine này không đặt màu, cỡ chữ hay bo góc. | — |
| Ngôn ngữ giao diện | Tiếng Việt là ngôn ngữ đầu tiên và phải hoàn chỉnh ở P1; tiếng Anh có thể thiếu màn (chỗ thiếu hiện tiếng Việt). Mỗi Người dùng chọn riêng, đồng bộ theo Người dùng. **Lần đầu mở app:** theo ngôn ngữ thiết bị nếu là tiếng Việt hoặc tiếng Anh; ngôn ngữ thiết bị khác → tiếng Việt (P1). | FR-43, FR-44, FR-45 |
| Nhãn trong spine | Nhãn tiếng Việt là bản P1 chính thức. Nhãn tiếng Anh in nghiêng trong ngoặc là nhãn bản tiếng Anh. | memlog |
| Mô hình Quỹ | Quỹ là **Tài khoản tiền loại Quỹ**. Giao dịch **không có trường Quỹ**. Thu/Chi trong Tài khoản riêng của người khác bị ẩn hoàn toàn; chỉ Chuyển khoản vào/ra hiện, phía Quỹ ghi "Tài khoản riêng của <tên Thành viên>". | FR-13, addendum §3 |
| Quy tắc ưu tiên (Money Manager) | Theo PRD §0, đúng thứ tự: **(1)** điều PRD đã ghi rõ thắng, kể cả các chỗ "khác Money Manager có chủ đích" và danh sách "Không chép" ở addendum §11; **(2)** với chi tiết PRD chưa viết của một tính năng chung, theo Money Manager bản **Android 4.13.3**; **(3)** quy tắc này không quyết thay cho phần riêng của OurMoney (Hộ, Vai trò, Tài khoản riêng, Gói, Trợ lý AI) — nghi ngờ thì hỏi chủ sản phẩm. Điều giữ và điều từ chối từ các nguồn tham khảo: §Inspiration & Anti-patterns. | PRD §0, addendum §11 |

## Inspiration & Anti-patterns

**Money Manager (Realbyte, Android 4.13.3) — nguồn tham khảo hành vi.** Cả nhà đang dùng nó; OurMoney phải thay được nó (SM-1). Giữ, theo quy tắc ưu tiên ở Foundation:
- Cách xem sổ Ngày / Lịch / Tuần / Tháng / Tổng kết, Ghi chú theo ngày, Carry-over (FR-25, FR-54, FR-55).
- Ô số tiền kiểu máy tính bỏ túi, ghi từ Mẫu, gợi ý ghi chú (FR-16).
- Phí chuyển khoản là Chi của nguồn, số tiền âm cho hoàn tiền, sao chép, sửa hàng loạt, Trả góp tính đủ vào ngày mua (FR-14, FR-51, FR-52, FR-53).
- Nhóm Tài khoản tiền, Tính vào tổng, Chuyển khoản tính như Chi, thẻ tín dụng với Chu kỳ sao kê (FR-7, FR-9, FR-50).
- Widget ghi nhanh và widget tổng (FR-22).
- Tiêu đề ngày của cách xem Ngày: số ngày lớn, chip thứ (Chủ nhật, Thứ Bảy có tông riêng), tháng.năm nhỏ, Thu/Chi của ngày bên phải; chạm tiêu đề ngày mở form ghi với ngày đó; trong chi tiết Tài khoản tiền, [+] và tiêu đề ngày điền sẵn Tài khoản tiền đó (FR-25, FR-7, FR-11; Story 4.12, Vuong duyệt 08/12/2026).
- Mật độ và điều hướng (rà soát UX 08/12/2026, Vuong duyệt; Story 4.13–4.19): danh sách Daily gom khối theo ngày, mỗi Giao dịch một hàng gọn; thanh tổng Thu/Chi/Còn lại thấp ở đầu Sổ và ghim khi cuộn; tab **Tài khoản** ở thanh dưới; Cài đặt là danh sách hàng "tên · giá trị"; nút sửa/thêm trên thanh trên.
- **Không** chép giao diện của Money Manager; hình thức theo DESIGN.md (riêng bố cục tiêu đề ngày và mật độ danh sách theo Money Manager như trên; màu và chữ vẫn là token của DESIGN.md).

**Stitch ("OurMoney Vietnam Design System") — nguồn hình thức.** Giữ: một màu jade, bề mặt tonal, bo góc mềm, Plus Jakarta Sans, chữ số bằng chiều rộng, nút [+] giữa thanh dưới.

**Từ chối (và vì sao):**

| Từ chối | Vì sao |
|---|---|
| Tỉ lệ chia (50/50, 60/40), "ai nợ ai", quyết toán chia tiền | OurMoney là sổ chung, không có khái niệm công nợ giữa Thành viên |
| Thanh % Ngân sách trên Home | Home là ghi nhanh + liếc số dư; Ngân sách ở Reports và Book › Tổng kết (D) |
| Bàn phím hiểu số theo nghìn, chip +10k / +50k / +100k | Ô số tiền theo đồng; phím `000` (UJ-2) |
| Câu "đã mã hoá", "đã xác minh", "đã đồng bộ hết", "khớp sao kê" | Không đúng sự thật (PRD §8: không có mã hoá đầu cuối; app không thấy sao kê) |
| Badge "sức khoẻ tài chính", chuỗi ngày ghi, emoji khen thưởng | Giọng trung tính, không trò chơi hoá |
| Chuông thông báo trong app | Không có hộp thư thông báo ở P1 |
| "Chế độ đối chiếu", ô đánh dấu khớp, "Mark all matched" | Đối chiếu là so bằng mắt (UJ-3) |
| Trường / chip / cột "Quỹ" trên Giao dịch; dòng gộp "Tài khoản riêng" trong breakdown | Quỹ là Tài khoản tiền (FR-13) |
| Cột / nhãn "Đã đồng bộ" | Đồng bộ xong là không có dấu gì (FR-20) |
| Amber ngoài dấu chờ đồng bộ; indigo cho đồng bộ; avatar Thành viên chồng nhau | Giữ amber hiếm để có nghĩa; không có quan hệ công nợ để minh hoạ |
| Từ tự chế: *Ledger Fund, Household Fund, Source, Timestamp, Family Owner, Cloud Vault, Records, Deposits, Reallocated* | Dùng đúng thuật ngữ PRD §3 |

## Information Architecture

### Khung điều hướng

Mốc cửa sổ theo lớp kích thước Material 3 (cùng số với DESIGN.md › Layout & Spacing): **compact** < 600dp, **medium** 600–839dp, **expanded** ≥ 840dp.

**Compact và medium (app Android, web điện thoại, cửa sổ hẹp):**

- `{components.top-app-bar}`: `{components.household-switcher}` (*Nhà Minh ▾*) + `{components.role-chip}`; căn cuối là hành động của màn (icon) và cuối cùng nút **⚙ "Hộ và Cài đặt"** trên mọi màn gốc của tab (Story 4.19). Một switcher duy nhất.
- `{components.bottom-nav}`: **Trang chủ · Sổ · [+] · Báo cáo · Tài khoản** (*Home · Book · [+] · Reports · Accounts*; Vuong chốt 08/12/2026, theo Money Manager; đóng phần nhãn thanh dưới của UX-Q5). Nút giữa là `{components.fab-record}`. Người xem: 4 ô, không có [+].
- Tab **Tài khoản** là S24, trên cùng có `{components.segmented-tabs}` **Tài khoản chung · Tài khoản riêng** (Vuong, 31/12/2026; Tài khoản riêng = nội dung S29). Mọi Vai trò thấy tab này (Người xem chỉ đọc).
- Nút **⚙** mở hub **Hộ và Cài đặt** (S20), thứ tự: Thành viên & Lời mời · Cài đặt Hộ · Đám tiệc · Ăn uống · Danh mục · Mẫu giao dịch · Giao dịch định kỳ · Thùng rác · Cài đặt (Đám tiệc thêm 08/12/2026, Epic 15, §Đám tiệc; Ăn uống thêm 13/12/2026, Epic 21, §Ăn uống — chỉ hiện khi Hộ bật module, riêng Chủ hộ luôn thấy để bật). Hub và các màn con của nó không thuộc tab nào: màn toàn phần có quay lại + tiêu đề, **không** bottom-nav, không [+] `[ASSUMPTION]`. Trong spine này "⚙ › X" là đường tới X qua nút đó. Chọn ⚙ thay ảnh đại diện vì hub chủ yếu là việc của Hộ, không phải của riêng người dùng, và Money Manager cũng dùng biểu tượng bánh răng; chip Vai trò giữ nguyên cạnh switcher. (Trước Story 4.19: tab thứ năm là **Hộ**, hub gồm cả Tài khoản tiền và Quỹ.)
- Modal chồng tối đa một lớp `[ASSUMPTION]`.

**Expanded (web máy tính):**

- `{components.sidebar-nav}`: household-switcher ở đầu → nút "+ Ghi giao dịch" (`{components.sidebar-record-button}`) → **Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt** (từ Story 4.19, khớp thanh dưới và nút ⚙; trước đó: Home · Book · Reports · Money accounts · Funds · Categories · Household & members · Settings) → cuối: trạng thái đồng bộ + người dùng. Mục "Hộ và Cài đặt" mở cùng hub S20 trong vùng nội dung và được chọn khi đang ở bất kỳ màn nào của hub.
- Nút "+ Ghi giao dịch" là lối ghi của desktop thay cho [+] (expanded không có bottom-nav): cố định ở mọi màn, mở `{components.record-form-panel}` tab Chi. Người xem và Người ghi tạm khoá không có nút này (như [+]). (Sprint Change Proposal 08/12/2026) Ở S26/S27 nút này điền sẵn Tài khoản tiền đang xem (§S11 › Điền sẵn theo ngữ cảnh; Story 4.12).
- Từ Story 4.19, Mẫu, Định kỳ, Thùng rác và Cài đặt Hộ nằm trong hub "Hộ và Cài đặt" ở mọi cỡ cửa sổ (thay L và phần desktop của A); Cài đặt không còn liệt kê Mẫu, Định kỳ, Thùng rác trên desktop.

**Home** (sắp lại theo việc hay làm từ Story 4.13 và 4.15, Sprint Change Proposal 08/12/2026, bố cục gọn; mockup [key-home-mobile](mockups/key-home-mobile.html) còn thứ tự cũ, spine thắng): dòng "N Giao dịch chờ đồng bộ" ở **đầu nội dung**, ngay dưới dải offline (ẩn khi N = 0, không chạm được) · Period card gọn (`{components.summary-card}` biến thể Home: dòng đầu "Kỳ này · 05/11 – 04/12/2026 · Ngày 24/30" là heading; Còn lại; ô Thu, Chi không icon; một dòng phạm vi + ⓘ; nhãn Kỳ tĩnh, không có period-selector) · banner đề xuất từ AI khi có (Epic 14) · banner thông báo chung `{components.announcement-banner}` khi có (Story 12.9, §Thông báo chung từ OurMoney) · nút ghi nhanh dưới heading "Ghi nhanh": từ Story 4.20 (Sprint Change Proposal 10/12/2026, phương án A) là **ba ô bằng nhau một hàng** `{components.quick-entry-tile}` Chi | Thu | Chuyển, mỗi ô vòng icon trên nhãn, ô Chi nổi nhất (expanded: icon bên trái nhãn, nhãn đầy đủ "Ghi khoản chi", "Thu", "Chuyển khoản"); thay một nút chính + hai nút phụ của Story 4.11 · hàng Mẫu giao dịch (cuộn ngang, có *Sửa*) · **5 Giao dịch gần đây** (một khối `{components.day-group}` không tiêu đề ngày; *Xem tất cả trong Sổ*) · **Số dư** thu gọn: mỗi nhóm một hàng `{components.account-group-header}` (tên nhóm + tổng nhóm), mặc định thu gọn, chạm mở nhóm ngay tại chỗ `[ASSUMPTION]`, rồi tổng và link "Xem Tài khoản tiền" (→ tab Tài khoản). Từ P3, ở Gói Miễn phí trên app mobile: một `{components.ad-native-card}` ngay dưới "Giao dịch gần đây", trên "Số dư" (§Quảng cáo ở Gói Miễn phí). Tiêu đề phần (heading, `label-lg`): "Ghi nhanh", "Mẫu giao dịch", "Giao dịch gần đây", "Số dư"; "Kỳ này" là dòng đầu của Period card. Khoảng cách giữa phần `space-md`. Expanded: hai cột khi nội dung ≥ 960 (trái: Period card, các banner (đề xuất từ AI, thông báo chung), nút ghi, Mẫu, Giao dịch gần đây; phải: Số dư, các nhóm mặc định mở) `[ASSUMPTION ngưỡng]`.

**Thẻ Ăn uống trên Home** (Sprint Change Proposal 13/12/2026, Epic 21): khi Hộ bật Ăn uống và có ít nhất một hồ sơ, Home có `{components.meals-today-card}` "Hôm nay ăn gì" ngay sau Period card `[ASSUMPTION — UX-Q38]`: bữa kế tiếp (theo giờ: trước 10:00 sáng, trước 14:00 trưa, trước 17:00 phụ, còn lại tối `[ASSUMPTION]`) với tên các món, và mỗi người một dòng "1.250 / 1.600 kcal" kèm `{components.intake-status-tag}`; chạm mở S61. Module tắt hoặc chưa có hồ sơ: không có thẻ.

**Báo cáo** (UX-Q4, Vương chốt 25/11/2026): ba tab trên cùng `{components.primary-tabs}` **Báo cáo · Xu hướng · Ngân sách** (S16 · S17 · S18). Thanh trên có menu ⋮: "Xuất" và "Loại Giao dịch điều chỉnh khỏi Thu/Chi" (mục có dấu check; Story 4.16, trước đó là công tắc dưới thẻ tóm tắt). Tab Báo cáo: period-selector → `{components.summary-strip}` (ô Thu/Chi chọn loại cho tab Danh mục) → `{components.segmented-tabs}` → biểu đồ → danh sách; không còn thẻ Kỳ to. Tab mở lần đầu: Báo cáo; giữ tab đang xem khi rời và quay lại trong phiên `[ASSUMPTION]`.

**Màn con và bottom-nav.** Màn con mở từ một tab (chi tiết Tài khoản tiền, chi tiết thẻ, Tài khoản tiền đã xoá, S12…) giữ `{components.bottom-nav}` với tab cha đang chọn (ví dụ Tài khoản). Bottom-nav **ẩn** ở S11, ở màn sửa toàn phần (sửa Ngân sách, S25, S15, các form khác) và ở hub "Hộ và Cài đặt" cùng các màn con của nó (S20–S23, S30–S35; Story 4.19), nơi thanh trên có ✕ hoặc quay lại + tiêu đề. S12 giữ bottom-nav; từ Calm Layers (11/12/2026) thanh `{components.bottom-action-bar}` (Xoá · Sửa Giao dịch) nằm ngay trên bottom-nav.

**Đầu màn dành cho số liệu** (Story 4.16–4.18): nút quản lý (tạo, sửa, sắp xếp, xoá, đặt Ngân sách) nằm trên thanh trên dạng icon hoặc trong ⋮, không là nút lớn đầu nội dung. Trạng thái trống vẫn có một hành động trong `{components.empty-state}`.

### Quyết định vị trí A–M

| | Nội dung | Vị trí đã chốt |
|---|---|---|
| A | Cài đặt của Hộ: ngày bắt đầu Kỳ + ngày đầu tuần, Carry-over, bật/tắt Danh mục con, Tiền tệ phụ + tỷ giá, Loại vàng + giá quy đổi, Cập nhật giá (S53) | Mục **Cài đặt Hộ** trong hub **Hộ và Cài đặt** (⚙ trên mobile, mục sidebar trên desktop; Story 4.19). Trước đó: hub Hộ / Household & members |
| B | Quỹ | Đoạn **Quỹ** của tab **Tài khoản** (`segmented-tabs` Tài khoản tiền · Quỹ; Story 4.19), là cách xem lọc các Tài khoản tiền loại Quỹ. Trước đó: mục Tài khoản riêng trong hub + sidebar |
| C | Biểu đồ tài sản ròng | Đầu màn **Tài khoản tiền**, thu thành một hàng tóm tắt, chạm mở biểu đồ (Story 4.18) |
| D | Ngân sách: đặt và xem | Tab **Ngân sách** trong **Báo cáo** (UX-Q4 đã đóng); sửa hạn mức là màn con toàn phần |
| E | Danh sách Ghi chú theo ngày | Cách xem **Notes** trong bộ chuyển cách xem của Sổ |
| F | Xuất Excel | Cả hai chỗ: nút Xuất ở Báo cáo/Sổ (chọn định dạng + khoảng) **và** Cài đặt cạnh JSON |
| G | Tài khoản tiền đã xoá | Lối vào cuối màn **Tài khoản tiền** |
| H | Chuyển quyền Chủ hộ / Rời Hộ / Xoá Hộ | Chuyển quyền trên **chi tiết Thành viên**; Rời Hộ và Xoá Hộ ở cuối **Thành viên & Lời mời**, trong nhóm riêng "Vùng nguy hiểm" (`{components.danger-zone}`, Calm Layers 11/12/2026), cách xa nút "Tạo Lời mời" |
| I | Màn mở đầu của Sổ, độ trong suốt widget, màu icon Danh mục (từ Story 4.21) | **Cài đặt › Hiển thị**, cạnh sáng/tối |
| J | Chính sách bảo mật, rút lại đồng ý | **Cài đặt › Giới thiệu & pháp lý** |
| K | Gợi ý "Thêm vào màn hình chính" + cảnh báo dữ liệu chưa đồng bộ trên iPhone | Một lần ngay sau khi nhận Lời mời / đăng nhập trên Safari iPhone; cảnh báo lặp lại theo quy tắc ở §Đồng bộ |
| L | Desktop: Templates, Recurring, Trash | ~~Dưới Settings~~ Từ Story 4.19: trong hub **Hộ và Cài đặt** như mobile |
| M | Sửa / dừng Trả góp | Cả **chi tiết thẻ tín dụng** lẫn **chi tiết Giao dịch Chi gốc**; cùng một hành động |

### Danh mục bề mặt

Gộp từ 108 dòng khả năng P1 của [ia-closure-v2.md](.working/ia-closure-v2.md) §1. Cột "Hành vi" trỏ tới Key Flow (UJ), bảng ở §Hành vi theo Money Manager (HV-n) hoặc mục riêng.

| # | Bề mặt | Mobile | Desktop | FR / CR | Hành vi |
|---|---|---|---|---|---|
| S1 | Đăng nhập: Google, email/mật khẩu, tạo tài khoản email, quên mật khẩu | lối vào | lối vào | FR-1 | §Đăng nhập, UJ-1 |
| S2 | Đồng ý xử lý dữ liệu (link chính sách) | sau đăng nhập lần đầu | như mobile | CR-1, CR-2 | UJ-1 |
| S3 | Tạo Hộ (tên, ngày bắt đầu Kỳ, Tiền chính) / "Tôi có mã mời" | lối vào lần đầu; Hộ thứ hai từ switcher | như mobile | FR-3, FR-4, FR-11, FR-23, FR-44 | UJ-1 |
| S4 | Nhận Lời mời (deep link hoặc mã) | lối vào; "Tham gia bằng mã" ở S3, S9 | như mobile | FR-4, FR-21 | UJ-1, §State |
| S5 | Gợi ý "Thêm vào màn hình chính" (Safari iPhone) | một lần sau S4/S1 | — | FR-56, addendum §10 | UJ-1, §Đồng bộ |
| S6 | Màn khoá (PIN / sinh trắc) + cài PIN | phủ mọi màn; cài ở S34 | như mobile | FR-2, FR-21 | §Đăng nhập, UJ-2 |
| S7 | Màn bắt buộc cập nhật | hệ thống | hệ thống | FR-36 | §State |
| S8 | Trang xoá tài khoản công khai | URL web ngoài app | như mobile | FR-31, CR-10 | HV-21, §Đăng nhập |
| S9 | Household switcher: danh sách Hộ, "Tạo Hộ mới", "Tham gia bằng mã" | thanh trên | đầu sidebar | FR-3, FR-4 | §Component |
| S10 | Home | tab Trang chủ | Home | FR-7, FR-13, FR-16, FR-20, FR-23, FR-25 | UJ-2 · [mockup](mockups/key-home-mobile.html) |
| S11 | Form Giao dịch: Thu / Chi / Chuyển khoản nội bộ; ghi từ Mẫu | [+], nút ghi nhanh, hàng Mẫu, tiêu đề ngày (Sổ › Ngày, S26, S27), widget, nhắc, thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app (HV-23) | `{components.record-form-panel}` từ "+ Ghi giao dịch" trên sidebar (mọi màn), nút ghi nhanh ở Home, "Giao dịch mới" / "Chuyển khoản" ở đầu trang Book, tiêu đề ngày ở S26, S27 | FR-11, FR-14, FR-16, FR-19, FR-45, FR-53 | §S11, UJ-2, UJ-3, HV-1…5, 12, 16, 17 · mockup [từ Mẫu](mockups/key-quick-add-mobile.html), [đủ trường + Chuyển khoản](mockups/key-record-form-transfer-mobile.html) |
| S12 | Chi tiết Giao dịch (Lịch sử sửa, ảnh, Trả góp; Story 4.17: Sửa · Sao chép · Xoá trên thanh trên; từ Calm Layers: đầu màn là `hero-card` (icon Danh mục, số tiền, ngày giờ), nhóm "Thông tin" và "Lịch sử sửa" là `grouped-list`, Sao chép giữ trên thanh trên, **Xoá và Sửa Giao dịch xuống `bottom-action-bar`**) | chạm dòng | Enter / chạm dòng bảng | FR-14, FR-15, FR-19, FR-51, FR-53 | UJ-2, HV-1, 6, §Quyền riêng tư |
| S13 | Sổ: Ngày · Lịch · Tuần · Tháng · Tổng kết · Notes; tìm, lọc (đầu ghim `book-toolbar`, Story 4.14), chọn nhiều, Xuất | tab Sổ | — | FR-25, FR-31, FR-52, FR-54, FR-55 | UJ-2, HV-7…10 · [mockup](mockups/key-book-mobile.html) |
| S14 | Sổ dạng bảng (`{components.book-table}`; lọc nhiều điều kiện, thẻ tóm tắt theo Tài khoản tiền) | — | Book | FR-7, FR-21, FR-25, FR-52 | UJ-3, §Bàn phím desktop · [mockup](mockups/key-book-desktop.html) |
| S15 | Form Ghi chú theo ngày | từ Sổ (Ngày, Lịch, Notes) | như mobile | FR-55 | HV-10 |
| S16 | Báo cáo theo khoảng (Danh mục, Tài khoản tiền, Quỹ, Người tạo), công tắc Giao dịch điều chỉnh, Xuất | Báo cáo › tab Báo cáo | Reports › Báo cáo | FR-8, FR-13, FR-24, FR-31, FR-50 | UJ-3, UJ-5, HV-3, HV-18 · [mockup](mockups/key-period-report-mobile.html) cột 1 |
| S17 | Xu hướng nhiều khoảng; xu hướng của một Danh mục | Báo cáo › tab Xu hướng | Reports › Xu hướng | FR-24 | HV-8 · [mockup](mockups/key-period-report-mobile.html) cột 2 |
| S18 | Ngân sách: đặt và so với thực chi | Báo cáo › tab Ngân sách (D) | Reports › Ngân sách | FR-26 | UJ-3, HV-11 · [mockup](mockups/key-budget-mobile.html) |
| S19 | Sheet Xuất (định dạng, khoảng) | Báo cáo, Sổ (menu ⋮), Cài đặt | như mobile | FR-31, FR-57 | HV-2 · [mockup](mockups/key-period-report-mobile.html) cột 4 |
| S20 | Hub **Hộ và Cài đặt** (trước Story 4.19: tab Hộ) | nút ⚙ trên thanh trên | mục "Hộ và Cài đặt" của sidebar | — | §IA |
| S21 | Thành viên & Lời mời (tạo/thu hồi Lời mời; Rời Hộ, Xoá Hộ trong nhóm "Vùng nguy hiểm" cuối màn) | ⚙ › Thành viên & Lời mời | Hộ và Cài đặt › Thành viên & Lời mời | FR-4, FR-6, FR-31 | UJ-1, HV-21 |
| S22 | Chi tiết Thành viên (đổi Vai trò, xoá, chuyển quyền Chủ hộ) | từ S21 | từ S21 | FR-6 | HV-21 |
| S23 | Cài đặt Hộ (gồm Tiền tệ và vàng) | ⚙ › Cài đặt Hộ | Hộ và Cài đặt › Cài đặt Hộ | FR-11, FR-12, FR-23, FR-54, FR-67, FR-68 | HV-4, 9, §Vàng |
| S24 | Tài khoản tiền (biểu đồ tài sản ròng, nhóm, tổng, sắp xếp, nhóm "Đã ẩn", lối vào Tài khoản tiền đã xoá) | tab Tài khoản (đoạn Tài khoản chung) | Tài khoản | FR-7, FR-10, FR-13 | HV-15 · [mockup](mockups/key-money-accounts-mobile.html) |
| S25 | Form Tài khoản tiền (mọi loại, kể cả Quỹ, thẻ và Vàng; Tài khoản nhận tiền mặc định với Tài khoản riêng) | từ S24, S29 | như mobile | FR-7, FR-9, FR-10, FR-11, FR-13, FR-50, FR-66 | HV-3, 15, 19, §Vàng |
| S26 | Chi tiết Tài khoản tiền (Ngày/Tháng/Năm; Điều chỉnh số dư) | chạm dòng ở S24 hoặc Số dư trên Home | như mobile | FR-7, FR-8 | UJ-3, HV-18 |
| S27 | Chi tiết thẻ tín dụng (Dư nợ, Số phải trả, Trả góp đang chạy, nút Trả) | biến thể của S26 | như mobile | FR-9, FR-53 | UJ-3, HV-1, HV-15 › S27 · [mockup](mockups/key-credit-card-mobile.html) |
| S28 | Tài khoản tiền đã xoá (khôi phục) | cuối S24 | cuối S24 | FR-7 | HV-15 |
| S29 | Tài khoản riêng (chỉ của chính mình; tổng, nhóm của Hộ, tài khoản chưa xếp nhóm theo loại, nhóm "Đã ẩn") | tab Tài khoản › đoạn Tài khoản riêng | Tài khoản › Tài khoản riêng | FR-13 | HV-19 |
| S30 | Danh mục (hai cấp; tạo, sửa, ẩn, xoá, sắp xếp; chọn icon) | ⚙ › Danh mục; Chủ hộ: bảng chọn Danh mục ở S11, S31, S32 › "Sửa Danh mục" (Story 20.1) | Hộ và Cài đặt › Danh mục; như compact từ bảng chọn | FR-12 | §Bề mặt kiểu cài đặt, HV-22 |
| S31 | Mẫu giao dịch + form Mẫu | ⚙ › Mẫu; *Sửa* trên hàng Mẫu ở Home | Hộ và Cài đặt › Mẫu | FR-16 | HV-20 |
| S32 | Giao dịch định kỳ: danh sách, form, lần lặp sắp tới, sửa/bỏ qua một lần | ⚙ › Giao dịch định kỳ | Hộ và Cài đặt › Giao dịch định kỳ | FR-17 | UJ-5 |
| S33 | Thùng rác (Giao dịch đã xoá, 30 ngày) | ⚙ › Thùng rác | Hộ và Cài đặt › Thùng rác | FR-14 | §State |
| S34 | Cài đặt (theo Người dùng) | ⚙ › Cài đặt | Hộ và Cài đặt › Cài đặt | FR-1, FR-2, FR-16, FR-22, FR-25, FR-31, FR-43, FR-56, FR-61, CR-1, CR-2 | bảng S34 bên dưới |
| S35 | Trình nhập (Money Manager: file sao lưu `.mmbak` hoặc file xuất Excel / Excel theo mẫu): xem trước, ánh xạ, dòng lỗi, tiến độ, danh sách việc khai lại | Cài đặt › Nhập | Settings › Import | FR-30, FR-57 | UJ-1, HV-2, 20 |
| S36 | Hộp thoại đăng xuất | Cài đặt › Tài khoản › Đăng xuất | Settings / menu người dùng cuối sidebar | FR-1 | §Đồng bộ |
| S37 | Luồng xoá tài khoản (hai bước) | Cài đặt › Tài khoản › Xoá tài khoản (3 chạm từ Home: ⚙ › Cài đặt › Xoá tài khoản) | Hộ và Cài đặt › Cài đặt | FR-31, CR-1, CR-10 | HV-21 |
| S38 | Widget Android: ghi nhanh | màn hình chính Android | — | FR-22 | HV-14 |
| S39 | Widget Android: tổng | màn hình chính Android | — | FR-22 | HV-14 |
| S40 | Thông báo nhắc ghi sổ | thông báo hệ thống | thông báo trình duyệt | FR-56 | HV-13 |
| S41 | Kết nối AI (MCP): bật/tắt cho Hộ (Chủ hộ), danh sách kết nối, tạo mã kết nối (hiện một lần + cách dán vào Claude), thu hồi, địa chỉ máy chủ cho claude.ai (Story 20.2) | Cài đặt › Kết nối AI | Settings › AI connections | FR-58 | §Kết nối AI |
| S42 | Đề xuất từ AI: danh sách thẻ đề xuất, sửa trên thẻ, Xác nhận / Bỏ, Xác nhận tất cả | banner trên Home; Cài đặt › Kết nối AI | như mobile, mở thành panel bên phải | FR-60 | §Kết nối AI |
| S43 | Trang cho phép kết nối (OAuth): tên ứng dụng AI, Hộ, quyền (đọc, đề xuất), Cho phép / Từ chối | mở từ claude.ai, chạy trên bản web | như mobile | FR-58 | §Kết nối AI |
| S44 | Thông báo ghi nhanh (nút Chi · Thu · Chuyển khoản) | thanh thông báo Android; bật ở Cài đặt › Ghi nhanh | — | FR-22 | HV-23 |
| S45 | Ô Cài đặt nhanh "Ghi Chi" | bảng Cài đặt nhanh Android | — | FR-22 | HV-23 |
| S46 | Lối tắt biểu tượng app: Ghi Chi, Ghi Thu, Chuyển khoản (Android); Ghi Chi, Ghi Thu (bản web đã cài, Android Chrome) | nhấn giữ biểu tượng app; ghim ra màn hình chính | — | FR-21, FR-22 | HV-23 |
| S47 | Thông báo chung từ OurMoney (đẩy): tin mới, ưu đãi; chạm mở một màn trong danh sách cho phép | thông báo hệ thống, kênh "Thông báo chung"; bật/tắt ở Cài đặt › Thông báo | thông báo trình duyệt (Web Push, mức cố gắng) | FR-61 | §Thông báo chung từ OurMoney |
| S48 | Đám tiệc: danh sách Sắp tới / Đã qua, tạo, Tra cứu Khách mời, tải file mẫu, Đám tiệc đã xoá | ⚙ › Đám tiệc | Hộ và Cài đặt › Đám tiệc | FR-62, FR-64, FR-65 | §Đám tiệc |
| S49 | Chi tiết Đám tiệc: Tổng quan (tổng kết, đối chiếu Tiền mừng, biểu đồ) · Chi phí · Khách mời; nhập, xuất Excel | từ S48, nhãn Đám tiệc trên dòng Giao dịch | như mobile, hai cột | FR-62…FR-65 | §Đám tiệc, UJ-7 |
| S50 | Form Đám tiệc (loại, tên, ngày, địa điểm, dịch vụ, Ngân sách, khoản dự kiến, ghi chú; đã xong; xoá) | từ S48, S49 | hộp thoại | FR-62 | §Đám tiệc |
| S51 | Form Khách mời, Thêm nhanh | từ S49 tab Khách mời | hộp thoại | FR-64 | §Đám tiệc |
| S52 | Chi tiết Tài khoản vàng (số lượng, giá trị quy đổi, giá và độ tươi, Mua/Bán vàng) | chạm hàng vàng ở tab Tài khoản (S24) hoặc Home › Số dư | như mobile | FR-66, FR-67, FR-68 | §Vàng |
| S53 | Sheet Cập nhật giá (hiện hành → mới, Áp dụng, Tự áp dụng) | S23, dải trên S24, S52 (Chủ hộ) | hộp thoại | FR-11, FR-68 | §Vàng |
| S54 | Form Loại vàng (tên, đơn vị, nguồn giá, giá quy đổi); biến thể "Loại vàng riêng" | S25, S23 (Chủ hộ); S25 Tài khoản riêng, chi tiết Tài khoản riêng bằng vàng (chủ Quỹ) | hộp thoại | FR-66, FR-67 | §Vàng |
| S55 | Gói của bạn (P3): Gói đang áp cho Hộ đang mở + nguồn + hạn; quà tặng và mã của mình, áp cho Hộ nào; "Nhập mã ưu đãi" (web, Android) | Cài đặt › Gói | Hộ và Cài đặt › Cài đặt › Gói | FR-33, FR-69, FR-70 | §Gói, mã ưu đãi và trang quản trị |
| S56 | Quản trị › Tổng quan: thống kê tổng hợp, link GA4 (P3, chỉ tài khoản có quyền quản trị) | — | `/admin` (bản web) | FR-71 | §Gói, mã ưu đãi và trang quản trị |
| S57 | Quản trị › Người dùng: tìm theo email, danh sách kết quả | — | `/admin/users` | FR-71 | như trên |
| S58 | Quản trị › Chi tiết người dùng: thông tin, Gói và nguồn, dấu hiệu, hành động (tặng, thu hồi, khoá, chặn đổi mã) | — | `/admin/users/<uid>` | FR-69, FR-71 | như trên |
| S59 | Quản trị › Mã ưu đãi: danh sách lô, tạo lô, lần đổi, tắt lô hay mã | — | `/admin/promo` | FR-70, FR-71 | như trên |
| S60 | Quản trị › Dấu hiệu gian lận: danh sách, xử lý tay | — | `/admin/fraud` | FR-71 | như trên |
| S61 | Ăn uống › Hôm nay: chọn ngày (hôm nay, mai, ngày bất kỳ), Cả nhà / từng người, các bữa và món, thẻ kcal và protein từng người so với mục tiêu ngày và tuần, dải đề xuất AI | ⚙ › Ăn uống (tab đầu); thẻ "Hôm nay ăn gì" trên Home | Hộ và Cài đặt › Ăn uống | FR-75, FR-72 | §Ăn uống |
| S62 | Sheet món: Đã ăn / Không ăn / bỏ dấu, đổi lượng, đổi món, cách nấu, ghi chú, xoá | chạm một món ở S61 | hộp thoại | FR-75 | §Ăn uống |
| S63 | Thêm món: món phát sinh hôm nay, hoặc lên thực đơn một ngày, bữa cho một hay nhiều người; chép thực đơn một ngày | nút + ở S61 | hộp thoại | FR-75 | §Ăn uống |
| S64 | Thực phẩm: danh sách, tìm, lọc nhóm, ⭐; form Thực phẩm | ⋮ của module › Thực phẩm; "Thực phẩm mới" trong bộ chọn món | như mobile, bảng ở expanded | FR-74 | §Ăn uống |
| S65 | Ăn uống › Cá nhân: chọn người, mục tiêu và đánh giá kế hoạch, cân nặng và biểu đồ, thâm hụt, bảng 7 tuần | tab thứ ba của module | hai cột ở expanded | FR-73, FR-77 | §Ăn uống |
| S66 | Form Hồ sơ ăn uống kèm bước đồng ý; Bắt đầu chặng mới; Xoá hẳn hồ sơ | S65 › Sửa / "Thêm người"; S69 khi tạo hồ sơ mới | hộp thoại 560 | FR-73, FR-72 | §Ăn uống |
| S67 | Ăn uống › Đi chợ: khoảng bữa (gợi ý + Tuỳ chọn), danh sách gộp theo nhóm hoặc theo bữa, dấu Đã mua dùng chung, mục Mua sẵn / ăn ngoài, Gửi danh sách | tab thứ hai của module | hai cột ở expanded | FR-76 | §Ăn uống |
| S68 | Thực đơn đề xuất từ AI: xem trước theo ngày, bữa, kcal/protein so với mục tiêu, món sẽ thay; Áp dụng / Bỏ | thẻ ở S42, dải ở S61 | hộp thoại rộng | FR-79 | §Ăn uống |
| S69 | Nhập file Excel Ăn uống: chọn file, ghép người với hồ sơ, xem trước, nhập, hoàn tác | ⋮ của module › Nhập từ Excel; trạng thái trống của S61 | như mobile | FR-78 | §Ăn uống |
| S70 | Cài đặt Ăn uống: bật/tắt module (màn đồng ý), cho AI đọc và đề xuất thực đơn, danh sách hồ sơ, lần nhập | ⋮ của module › Cài đặt Ăn uống; hub › Ăn uống khi module tắt (Chủ hộ) | như mobile | FR-72, FR-79 | §Ăn uống |

**Nội dung S34 Cài đặt** (một danh sách `{components.settings-row}` từ Story 4.18; từ Calm Layers mỗi nhóm dưới đây là một `{components.grouped-list}` — tiêu đề nhóm nhỏ đậm ngoài thẻ, các hàng trong một thẻ trắng: mỗi mục một hàng "tên / giá trị hiện tại", chạm mở sheet chọn (expanded: hộp thoại), đổi ngay; công tắc giữ ở cuối hàng; nhóm theo thứ tự): Bảo mật (khoá PIN/sinh trắc, thời gian hỏi lại — FR-2) · Ngôn ngữ (FR-43) · Hiển thị: sáng/tối, chủ đề màu, **màu icon Danh mục** (Story 4.21: Theo danh mục · Theo loại giao dịch · Đơn sắc, mặc định Theo danh mục; §Màu icon Danh mục), màu Thu/Chi, màn mở đầu của Sổ, độ trong suốt widget (Android) — FR-25, FR-22 · Nhắc ghi sổ (FR-56) · Ghi nhanh (chỉ app Android; Chủ hộ, Người ghi): công tắc "Thông báo ghi nhanh", "Thêm ô vào Cài đặt nhanh" — FR-22, HV-23 · Thông báo (mọi Vai trò; app Android và bản web; Story 12.9): công tắc "Thông báo từ OurMoney" — FR-61, §Thông báo chung từ OurMoney · Xoá gợi ý ghi chú (FR-16) · Dữ liệu: Nhập, Xuất Excel, Xuất JSON (FR-30, FR-31, FR-57) · **Kết nối AI** (S41, FR-58) · Giới thiệu & pháp lý: chính sách bảo mật, rút lại đồng ý (CR-1, CR-2) · **Tài khoản**: email đăng nhập, Đăng xuất (FR-1) · **Vùng nguy hiểm** (`{components.danger-zone}`, nhóm cuối, Calm Layers `[ASSUMPTION]`): Xoá tài khoản (FR-31), vẫn 3 chạm từ Home. Từ Story 4.19 desktop không thêm Templates, Recurring, Trash ở đây nữa (đã có trong hub, L). Cùng cách nhóm cho mọi màn con của hub (S20–S23, S30–S35): **Cài đặt Hộ (S23)** gồm "Kỳ và tuần" (Ngày bắt đầu Kỳ, Ngày đầu tuần), "Ghi sổ" (Danh mục con, Chuyển số dư sang Kỳ sau — công tắc có mô tả một dòng), "Tiền tệ" (Tiền chính khoá, Tiền tệ phụ + nút tonal "+ Thêm Tiền tệ phụ" trong thẻ; từ Epic 16 thành "Tiền tệ và vàng" với hai nhóm "Tiền tệ phụ" và "Loại vàng", §Vàng và giá thị trường); thứ tự và nội dung hàng giữ như hiện nay.

**Màu icon Danh mục** (S34 › Hiển thị; Story 4.21; Sprint Change Proposal 10/12/2026, Vuong chốt 10/12/2026): một `{components.settings-row}` "Màu icon danh mục" ngay sau "Chủ đề màu", giá trị hiện tại ở dòng dưới. Chạm mở sheet chọn một (expanded: hộp thoại), ba hàng radio, mỗi hàng có dòng mô tả và một hàng xem trước năm icon thật (Ăn uống, Đi lại, Giải trí, Lương, Chuyển khoản): **Theo danh mục** (nhãn "Mặc định"; "Mỗi danh mục một màu theo icon") · **Theo loại giao dịch** ("Màu theo Chi, Thu và Chuyển khoản") · **Đơn sắc** ("Không màu, tương phản cao"). Chọn là áp ngay mọi màn, không tải lại; sheet đóng, tiêu điểm về hàng. Theo Người dùng, đồng bộ giữa các thiết bị của người đó như chủ đề màu (`users/{uid}.category_icon_style`); không đổi màn của Thành viên khác. Chưa chọn → Theo danh mục; giá trị app không biết → hiện Theo danh mục nhưng không xoá giá trị đã lưu. Mọi Vai trò, Android và web. Trình đọc màn hình đọc hàng "Màu icon danh mục, Theo danh mục, nút"; hàng xem trước là trang trí. Không có trong Money Manager (Money Manager dùng emoji màu cho từng Danh mục); đây là kiểu vẽ riêng của OurMoney.

**Bề mặt kiểu cài đặt** (chỉ trong spine): Lời mời — S21 "Tạo Lời mời" → chọn Vai trò → link + mã → bảng chia sẻ; danh sách Lời mời đang chờ kèm hạn và "Thu hồi" (FR-4); người nhận nhập mã ở S9 / S3 "Tham gia bằng mã". Danh mục (S30) — hai cấp, sắp xếp (§Interaction › Sắp xếp), ẩn, xoá (HV-22); Danh mục con tắt (S23) thì bộ chọn chỉ có cấp cha (FR-12). Mẫu (S31) — form như S11 nhưng số tiền tuỳ chọn, tab Chuyển khoản không có Danh mục (FR-16). Thùng rác (S33) — khôi phục từng dòng hoặc chọn nhiều `[ASSUMPTION]`. Ngôn ngữ, sáng/tối, màu Thu/Chi — áp ngay, không tải lại (FR-43).

## Voice and Tone

Microcopy. Giọng thương hiệu nằm ở `DESIGN.md` › Brand & Style.

| Nên | Không nên |
|---|---|
| Câu ngắn, nói việc đã xảy ra: "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng." (*Saved on this device. Will sync when online.*) | "Lỗi mạng", "Thao tác thất bại" không nói hậu quả |
| Nói con số gồm và không gồm gì: "Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi" (*Excludes internal transfers, except transfers counted as expense*); "Không gồm Tài khoản riêng của người khác" | Khẳng định chung chung: "Mọi giao dịch đã cập nhật", "Sổ đã xác minh", "Đã mã hoá" |
| Hộp thoại xác nhận nêu **số lượng** và **hậu quả**: "Đổi 12 Giao dịch, bỏ qua 2 Chuyển khoản." (FR-52); "Xoá Techcombank: 148 Giao dịch bị ảnh hưởng." (FR-7) | "Bạn có chắc không?" trống rỗng |
| Lỗi nói cách sửa: "Chưa xong — bỏ dấu + ở cuối hoặc gõ tiếp" | "Biểu thức không hợp lệ" |
| Dùng đúng thuật ngữ PRD §3 | Từ tự chế (§Inspiration & Anti-patterns) |
| Trung tính, không cảm thán, không khen thưởng | Chuỗi ngày ghi, huy hiệu, emoji |
| Nhắc ghi sổ không chứa số tiền, tên Tài khoản tiền hay tên Quỹ (FR-56) | Thông báo lộ số tiền trên màn hình khoá |

**Từ vựng.** Nhãn tiếng Việt = thuật ngữ PRD §3, viết hoa như PRD.

| Tiếng Việt (P1) | Tiếng Anh |
|---|---|
| Hộ | Household |
| Chủ hộ / Người ghi / Người xem | Owner / Recorder / Viewer — "Recorder" là nhãn hiển thị; mã vai trò trong code và API là `editor` (PRD §3), không đặt tên thứ ba |
| Thành viên, Lời mời | Member, Invite |
| Tài khoản tiền | Money account |
| Quỹ, Quỹ chung, Tài khoản riêng; Tài khoản riêng của Lan; Tài khoản nhận tiền mặc định | Fund, Shared fund, Private fund; Lan's private fund; Default receiving fund |
| Tài khoản thanh toán (của thẻ tín dụng) | Payment account |
| Báo cáo · Xu hướng · Ngân sách (tab Báo cáo) | Report · Trend · Budget `[ASSUMPTION]` |
| Danh mục (hai cấp, "Ăn uống › Đi chợ") | Category ("Food › Groceries") |
| Giao dịch; Thu; Chi; Hoàn (tag hoàn tiền) | Transaction; Income; Expense; Refund |
| Chuyển khoản nội bộ; Phí | Internal transfer; Fee |
| Mẫu giao dịch | Template |
| Kỳ | Period |
| chờ đồng bộ | Pending sync |
| Còn lại (Thu − Chi) | Remaining `[ASSUMPTION]` |
| Giao dịch điều chỉnh | Adjustment `[ASSUMPTION]` |
| Số dư, Dư nợ, Số phải trả, Trả góp, Ghi chú theo ngày, Ngân sách, Lịch sử sửa, Tiền chính, Tiền tệ phụ, Tính vào tổng, Chuyển khoản tính như Chi | dịch sát nghĩa khi làm bản tiếng Anh `[ASSUMPTION]` (P1 cho phép tiếng Anh thiếu, FR-43) |

Dữ liệu người dùng (tên Danh mục, Tài khoản tiền, Quỹ, Mẫu, ghi chú) không bao giờ dịch (FR-44).

**Định dạng số tiền và ngày** (FR-45, FR-11). Cách **đọc** cho trình đọc màn hình: §Accessibility Floor › Đọc số tiền.

| Trường hợp | Tiếng Việt | Tiếng Anh |
|---|---|---|
| Số tiền VND | `392.000 ₫` | `₫392,000` |
| Chi | `−392.000 ₫`, chữ `{colors.expense-text}` | `−₫392,000` |
| Thu | `+5.000.000 ₫`, chữ `{colors.income-text}` | `+₫5,000,000` |
| Hoàn tiền (Chi âm) | `+25.000 ₫` `{colors.income-text}` + tag "Hoàn", dưới Danh mục Chi gốc | `+₫25,000` + "Refund" |
| Thu âm | `−X ₫` `{colors.expense-text}` + tag "Giảm thu" `[ASSUMPTION]` | `−₫X` + "Income reversal" |
| Chuyển khoản nội bộ | không dấu, `{colors.transfer}`, "Techcombank → MoMo"; phí: "Phí −3.300 ₫" | như tiếng Việt |
| Tổng, Còn lại, Số dư âm (tài khoản, tổng nhóm, mọi tổng) | luôn có dấu `−` và chữ `{colors.expense-text}` khi âm: `−1.200.000 ₫` (Vương chốt 25/11/2026); tổng Thu `+`, tổng Chi `−` | như tiếng Việt |
| Tiền tệ có thập phân | `1.500,50 US$` | `US$1,500.50` |
| Ngày | `24/11/2026` | `Nov 24, 2026` |
| Kỳ | `05/11 – 04/12/2026` `[ASSUMPTION]` | `Nov 5 – Dec 4, 2026` |

Dấu `−` là U+2212. Số tiền lớn **không** viết tắt (`20k`, `1,2tr`) ở bất kỳ màn nào `[ASSUMPTION]`.

## Component Patterns

Hành vi. Đặc tả hình ảnh ở `DESIGN.md` › Components. Mọi thành phần tương tác có vùng chạm ≥ 48dp và hiện `{components.focus-ring}` khi nhận tiêu điểm bàn phím.

| Thành phần | Dùng ở | Quy tắc hành vi |
|---|---|---|
| `{components.top-app-bar}` | Mobile, mọi màn | Màn cấp 1: household-switcher + chip Vai trò, rồi hành động của màn (icon, ⋮) và nút ⚙ "Hộ và Cài đặt" ở cuối (đọc "Hộ và Cài đặt, nút"; Story 4.19); ở cỡ chữ lớn, chip xuống dòng, ⚙ và hành động không bị đẩy ra ngoài. Màn con: nút quay lại + tiêu đề, không có switcher; hành động quản lý của màn (S12 Sao chép — Sửa và Xoá ở `{components.bottom-action-bar}` từ Calm Layers; S24 +, ⋮; S26 Sửa, ⋮; S29 +; S21 Tạo Lời mời) ở cuối thanh, ẩn với Vai trò không được làm. S11: ✕ + tiêu đề ("Giao dịch mới", hoặc "Mẫu: Đi chợ" khi mở từ Mẫu). |
| `{components.bottom-nav}` | Compact/medium, màn cấp 1 và màn con của tab | 5 ô Trang chủ · Sổ · [+] · Báo cáo · Tài khoản; ô giữa là [+]. Không có ở hub "Hộ và Cài đặt" và màn con của nó. Chạm tab đang mở thì cuộn về đầu `[ASSUMPTION]`. Màn con giữ bottom-nav với tab cha đang chọn; **ẩn** ở S11 và màn sửa toàn phần (§IA › Màn con và bottom-nav); thay bằng `{components.batch-action-bar}` khi đang chọn nhiều. Người xem: 4 ô. Mục đang chọn đọc "đã chọn". |
| `{components.sidebar-nav}` | Expanded | Landmark điều hướng; mục đang mở có `aria-current`. Mục: Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt (Story 4.19). Dưới household-switcher là nút "+ Ghi giao dịch". Cuối: "N thay đổi chờ đồng bộ" (ẩn khi 0) + người dùng (menu: Đăng xuất). |
| `{components.sidebar-record-button}` ("+ Ghi giao dịch") | Expanded, mọi màn | Mở `{components.record-form-panel}` tab Chi (ngăn bên trên Book, hộp thoại ở màn khác). Nhãn đọc "Ghi giao dịch", vai trò nút. Ẩn với Người xem, Người ghi tạm khoá; Vai trò đổi khi đang mở → nút biến mất ngay. Ở S26/S27: điền sẵn Tài khoản tiền đó (Story 4.12). |
| `{components.book-header-actions}` | Expanded, Book (S14) | Xuất (menu ⋮) · "Chuyển khoản" (nút phụ) → tab Chuyển khoản · "+ Giao dịch mới" (nút chính) → tab Chi. Hai nút ghi ẩn với Người xem, Người ghi tạm khoá. |
| `{components.fab-record}` | Giữa bottom-nav | Mở S11 tab Chi, ngày giờ = bây giờ, Tài khoản tiền = lần dùng gần nhất `[ASSUMPTION]`; ở S26/S27: Tài khoản tiền đang xem (§S11 › Điền sẵn theo ngữ cảnh). Không hiện với Người xem. |
| `{components.household-switcher}` (S9) | Thanh trên / đầu sidebar | Danh sách Hộ kèm Vai trò; chọn → toàn app đổi Hộ. Cuối danh sách: "Tạo Hộ mới" · "Tham gia bằng mã" (→ nhập mã → S4). Một Hộ hiện tại (FR-3). |
| `{components.role-chip}` | Thanh trên, đầu sidebar | Chỉ đọc; nói vì sao một nút không có (FR-5). Đổi ngay khi Vai trò đổi (§State). |
| `{components.offline-banner}` | Đầu nội dung, mọi màn | "Offline · sẽ đồng bộ khi có mạng". Không chặn thao tác. Thông báo một lần khi mất mạng và khi có mạng lại ("Đã có mạng"). Biến thể cảnh báo: §Đồng bộ › Safari iPhone. |
| `{components.announcement-banner}` | Home (dưới Period card và banner đề xuất từ AI, trên "Ghi nhanh") | Thông báo chung từ Remote Config (Story 12.9, FR-61). Một banner, đóng bằng ✕ ("Ẩn thông báo"), không hiện lại trên máy đó; nút CTA tuỳ chọn mở một màn trong danh sách cho phép. Không chặn thao tác, không ở màn khác. Chi tiết: §Thông báo chung từ OurMoney. |
| `{components.period-selector}` | Sổ, Báo cáo (tab Báo cáo, Ngân sách), S14, S26 | `‹ khoảng ›` lùi/tiến; không có dòng chú thích dưới khoảng (Story 4.13: "Kỳ bắt đầu ngày N" chỉ trong sheet); chạm nhãn mở `{components.bottom-sheet}` "Khoảng báo cáo": Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn (FR-24), hàng đang chọn có dấu check; ở Sổ theo cách xem. Từ Story 24.14: ở Sổ và S26/S27 trên compact/medium, lướt sang trái là khoảng sau, sang phải là khoảng trước. Home **không** có bộ chọn này: Period card chỉ có nhãn Kỳ tĩnh. |
| `{components.view-switcher}` | Sổ | Ngày · Lịch · Tuần · Tháng · Tổng kết · Notes (FR-25, E). Mở lần đầu ở màn mở đầu Người dùng chọn (I). Cuộn ngang trên compact. Từ Calm Layers vẽ bằng `{components.segmented-control}`; hành vi không đổi. |
| `{components.summary-card}` | Period card (Home), thẻ theo Tài khoản tiền (S14), S27 | Luôn có chú thích phạm vi (FR-24, FR-50, FR-13), từ Story 4.13 là `{components.scope-note}` một dòng + ⓘ. **Carry-over không thuộc thành phần này**: chỉ áp ở Sổ › Ngày, Lịch, Tổng kết (HV-9). |
| `{components.summary-strip}` | Sổ (mọi cách xem trừ Notes), "Tổng của kết quả", Báo cáo (tab Báo cáo), S26, S14 (trên bảng) | (Story 4.13.) Một hàng Thu · Chi · Còn lại, không lặp dải ngày. Ở Sổ › Ngày, Lịch, Tổng kết, Còn lại gồm Carry-over khi bật (HV-9); Tuần, Tháng, Báo cáo và kết quả lọc thì không. Đọc thành một nhóm: "Thu kỳ này …, Chi kỳ này …, Còn lại …" rồi câu phạm vi đầy đủ. Ở Báo cáo › Danh mục, ô Thu và Chi là hai nút chọn loại (đọc "Chi, đã chọn"); Còn lại không chọn được. **Từ Story 24.14:** ở Sổ và S26/S27 ô thứ ba là **"Số dư cuối kỳ"** (≥ 0 màu Thu, âm màu Chi): Sổ là tài sản ròng của Hộ ở cuối ngày cuối khoảng (FR-10), S26/S27 là Số dư của Tài khoản tiền; không cộng Carry-over (dòng Carry-over vẫn hiện riêng). Khi đang tìm/lọc: ô này lại là Còn lại của kết quả ở Sổ, và bỏ trống ở S26/S27. |
| `{components.scope-note}` | Mọi thẻ/dải FR-13, FR-24 nêu: Period card, dải của Sổ và Báo cáo, Xu hướng, Ngân sách, "Tổng của kết quả", S14 | (Story 4.13; Vuong chốt 08/12/2026.) Một dòng ngắn "Không gồm Chuyển khoản, Tài khoản riêng người khác" (Ngân sách: "Không gồm Tài khoản riêng người khác") + nút ⓘ (đọc "Giải thích con số"). Nhãn đọc của dòng là câu đầy đủ: "Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi. Không gồm Tài khoản riêng của người khác." ⓘ mở sheet (expanded: hộp thoại) "Con số này gồm gì" với câu đầy đủ + "Phí chuyển khoản tính là Chi." (+ "Đã loại Giao dịch điều chỉnh." khi bật). Luôn hiện, không phụ thuộc Hộ có Tài khoản riêng hay không (FR-13). Widget tổng (S39) do hệ thống vẽ: giữ câu riêng của HV-14. |
| Thẻ theo Tài khoản tiền (`{components.summary-card}`) | S14 | **Một** thẻ có năm ô Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra (mỗi ô kèm ngày hoặc số Giao dịch) + Số dư cuối lớn, kèm dòng công thức FR-7; phí nằm trong Chi ("11 Giao dịch + 1 phí chuyển khoản"); Chuyển khoản tính như Chi đếm ở Chi `[ASSUMPTION — UX-Q14]`. |
| `{components.transaction-row}` | Home, Sổ, S26, S27 (trong `{components.day-group}`) | (Gọn từ Story 4.13.) Tầng 1: Danh mục (hoặc "Nguồn → Đích" với Chuyển khoản) · ghi chú cắt một dòng + tag/pill + số tiền có dấu. Tầng 2: Tài khoản tiền · Người tạo · giờ (Chuyển khoản: bỏ Tài khoản tiền vì đã có ở dòng 1); Người tạo đã xoá tài khoản hiện "Thành viên cũ" (FR-31); người đã rời Hộ giữ tên (FR-6). Phí chuyển khoản là dòng phụ "Phí −3.300 ₫" dưới số tiền của chính dòng Chuyển khoản, không có dòng Chi "Phí" riêng (UX-Q25 đã đóng). Biến thể (DESIGN): Chuyển khoản + phí, Tính như Chi, Hoàn, Thu âm, Điều chỉnh, Sắp tới, ảnh, Tài khoản riêng, bị từ chối, bản sửa không được giữ. Chạm → S12. Nhấn giữ hoặc hành động "Chọn" → chọn nhiều. Không có Danh mục, không có Quỹ trên dòng Chuyển khoản. **Từ Story 24.14:** tầng 1 chỉ có Danh mục con; tầng 2 là Danh mục cha · Tài khoản tiền (S26/S27: chỉ Danh mục cha) · Người tạo khi là người khác; giờ chỉ có trong S12 (Home vẫn hiện giờ hoặc ngày ngắn). |
| `{components.day-group}` | Sổ › Ngày (và danh sách ngày dưới Lịch, kết quả lọc), S26, S27, Home › Giao dịch gần đây | (Story 4.13, theo Money Manager.) Mỗi ngày một khối: tiêu đề ngày (Story 4.12, vẫn chạm để ghi), Ghi chú theo ngày (Story 11.3), rồi các hàng cách nhau bằng đường mảnh. Home: một khối không tiêu đề ngày. Đường mảnh và khối là trang trí, không đọc. Chế độ tối (Story 4.20): khối nền `surface-container`, sáng hơn nền màn rõ ràng. **Từ Story 24.14:** ở Sổ và S26/S27 khối phẳng, hết chiều ngang, không bo, không viền, không khoảng hở; tab Chi phí của Đám tiệc và Home vẫn là thẻ. |
| `{components.category-icon}` | Mọi nơi có icon Danh mục: Sổ, Giao dịch gần đây, picker Danh mục (S11, Bộ lọc), S30 và bộ chọn icon, chú giải và danh sách Báo cáo, Ngân sách, kết quả tìm, Thùng rác | (Story 4.21.) Màu theo cài đặt "Màu icon danh mục" của Người dùng (§Màu icon Danh mục). Trang trí: trình đọc màn hình bỏ qua vì tên Danh mục luôn đứng cạnh; màu không bao giờ là tín hiệu duy nhất. Biểu đồ không đổi theo màu icon `[ASSUMPTION — UX-Q28]`. |
| `{components.pending-pill}` | Dòng chưa đồng bộ | Chỉ trên **máy của người ghi**. Biến mất khi đồng bộ xong, không có hoạt ảnh "đã xong". Chữ + biểu tượng tĩnh. |
| `{components.private-fund-badge}` | Phía Tài khoản riêng của Chuyển khoản; Tài khoản riêng của mình ở Home › Số dư, S29 | Người khác thấy "Tài khoản riêng của Lan" (khoá), không chạm được. Chủ Quỹ thấy tên Quỹ ở dòng tên + badge khoá "Tài khoản riêng" (thay dòng loại với loại Quỹ). §Quyền riêng tư. |
| `{components.quick-entry-tile}` (Chi · Thu · Chuyển; expanded "Ghi khoản chi" · "Thu" · "Chuyển khoản") | Home, mọi cỡ cửa sổ, từ Story 4.20 | Ba ô bằng nhau một hàng, mỗi ô là một nút mở S11 đúng tab (expanded: hộp thoại `record-form-panel`); tiêu điểm về ô sau Lưu hoặc khi đóng. Nhãn đọc giữ như Story 4.11: "Ghi khoản chi", "Ghi khoản thu", "Ghi Chuyển khoản" (chứa chữ hiện trên ô). Không có trạng thái "đang chọn"; tiêu điểm chỉ hiện `focus-ring`, nền không đổi. Cỡ chữ lớn: nhãn xuống dòng trong ô, không thành hai hàng. Ẩn với Người xem, Người ghi tạm khoá (cả heading "Ghi nhanh"). Thay `quick-record-button` ở Home; widget S38 vẫn dùng `quick-record-button`. |
| `{components.quick-record-button}` ("+ Ghi khoản chi" · "+ Thu" · "⇄ Chuyển khoản"; trước Story 4.20) | Home tới Story 4.20; sau đó chỉ là kiểu nút widget S38 | Mở S11 đúng tab (expanded: hộp thoại `record-form-panel`). Nhãn đọc "Ghi khoản chi", "Ghi khoản thu", "Ghi Chuyển khoản" `[Vuong xác nhận 08/12]` (chứa chữ hiện trên nút). Là nút, không phải bộ chọn: không có trạng thái "đang chọn"; tiêu điểm chỉ hiện `focus-ring`. Ẩn với Người xem, Người ghi tạm khoá. |
| Hàng Mẫu (`{components.template-chip}`) | Home | Cuộn ngang (có nút ‹ › trên expanded). Mỗi chip: tên Mẫu + dòng phụ "số tiền · Tài khoản tiền" (bỏ số tiền khi Mẫu không có). Chạm Mẫu → S11 đã điền sẵn, tiêu điểm ở ô số tiền. Mẫu có sẵn số tiền → Lưu bật ngay. *Sửa* → S31. Ẩn với Người xem. Mẫu dùng Tài khoản riêng chỉ hiện cho chủ Quỹ (FR-13). |
| `{components.amount-input}` + `{components.keypad-key}` | S11, Điều chỉnh số dư, Ngân sách, tỷ giá | §Interaction › Ô số tiền; §S11. |
| `{components.book-toolbar}` | Sổ, S14 | (Story 4.14.) Đầu Sổ ghim khi cuộn: compact/medium hàng 1 bộ chuyển cách xem, hàng 2 khoảng + 🔍 (đọc "Tìm Giao dịch") + Bộ lọc (đọc "Bộ lọc" / "Bộ lọc, đang lọc 2 điều kiện"), hàng 3 `summary-strip`. 🔍 mở ô tìm thành một hàng dưới hàng 2, nhận tiêu điểm; ✕ trong ô xoá chữ; "Đóng tìm" hoặc Back đóng ô và bỏ từ khoá. Bộ lọc mở sheet "Bộ lọc" liệt kê sáu trường theo thứ tự dưới đây (mỗi hàng "tên · giá trị" mở đúng menu chọn của trường) + "Xoá bộ lọc", "Xong". Chip chỉ hiện cho trường đang lọc, mỗi chip có ✕. Cao hơn 40% cửa sổ (chữ lớn, màn ngang) thì không ghim `[ASSUMPTION]`. Expanded: một hàng khoảng · ô tìm · "Bộ lọc (n)" (mở popover cùng sáu trường) · nút đầu trang (Story 4.11). **Từ Story 24.14** (chung cho Sổ và S26/S27): bộ chuyển cách xem cuộn đi, chỉ khoảng + ba tổng ghim. Expanded: ô tìm và "Bộ lọc" lên hàng tiêu đề trang khi cửa sổ từ 1280; khoảng và tổng là hàng đầu của thẻ bảng. |
| `{components.filter-chip}` / `{components.filter-chip-active}` | Sổ, S14 | Từ Story 4.14 chỉ chip đang lọc hiện trên màn; các trường chưa lọc nằm trong sheet / popover Bộ lọc. Trường lọc, đúng thứ tự: Tài khoản tiền (chọn nhiều, hoặc theo loại, ví dụ "Mọi Quỹ"), Danh mục, Người tạo, Tag, Đám tiệc (FR-63), Loại, Khoảng thời gian (mặc định "Cả Kỳ") (FR-25). Không có chip Quỹ. Chip là nút mở menu chọn nhiều; chip đang lọc có nút ✕ riêng. AND giữa các chip. |
| "Tổng của kết quả" | Sổ (`{components.summary-strip}` trong đầu ghim), S14 (dải trên hàng tiêu đề của `{components.book-table}`, Story 4.14) | Khi có tìm/lọc: "N Giao dịch khớp" + Thu, Chi, Còn lại của kết quả (không gồm Carry-over) + "Chọn tất cả kết quả" (FR-52) + chú thích phạm vi. Thông báo "N Giao dịch khớp" sau khi bộ lọc ổn định. |
| `{components.batch-action-bar}` | Sổ, S14 | Hiện khi ≥ 1 dòng được chọn: "Đã chọn N" + Đổi ngày · Ghi chú · Tài khoản tiền · Danh mục · Tag · Xoá. Compact: thay chỗ bottom-nav, hai hàng (✕ + "Đã chọn N" / sáu hành động). Thông báo "Đã chọn N" khi số đổi. HV-7. |
| `{components.checkbox}` | Chế độ chọn nhiều, cột chọn S14 | Ô chọn bị tắt (Chuyển khoản vào/ra Tài khoản riêng của người khác, FR-52) vẫn nhận tiêu điểm và đọc lý do; lý do cũng hiện dưới meta của dòng: "Không sửa hàng loạt được Giao dịch có Tài khoản riêng của Lan" (*Can't batch edit a transfer with Lan's private fund*). |
| `{components.button-primary}` | Lưu, Xác nhận, Trả, Nhập | Tối đa một nút chính mỗi màn. Ghi rõ việc ("Lưu · 392.000 ₫", "Trả 2.500.000 ₫", "Nhập 1.204 dòng"). Chưa hợp lệ: tắt, dòng lý do ngay dưới, lý do cũng là gợi ý đọc của nút; nút vẫn nhận tiêu điểm. |
| `{components.confirm-dialog}` | Xoá, sửa hàng loạt, đổi cài đặt tính lại báo cáo, xoá tài khoản, bỏ form chưa lưu | Nêu số lượng + hậu quả + khôi phục được không. Luôn có Huỷ. Tiêu điểm đầu ở Huỷ với hành động phá huỷ `[ASSUMPTION]`; giữ tiêu điểm trong hộp thoại; đóng → tiêu điểm về nút đã mở nó. Xoá tài khoản/Hộ: hai bước (FR-31). |
| `{components.bottom-sheet}` / `{components.picker-sheet}` | Bộ chọn, menu, Xuất | Đóng bằng vuốt xuống, chạm scrim, Back hoặc nút "Đóng" (có thể chạm, không chỉ vuốt). Giữ tiêu điểm bên trong khi mở. |
| `{components.ad-native-card}` (P3) | Home (dưới "Giao dịch gần đây"), Sổ › Ngày (giữa hai khối ngày) | Quảng cáo native, Gói Miễn phí, app mobile (FR-35, Epic 17). Chỉ hiện khi quảng cáo đã tải xong lúc màn dựng; không có khung chờ, không giữ chỗ. ✕ ("Ẩn quảng cáo") ẩn thẻ native trên máy này 24 giờ; "Bỏ quảng cáo" mở màn Gói. Chạm nút hành động mở trang của nhà quảng cáo ngoài app. Chi tiết: §Quảng cáo ở Gói Miễn phí. |
| `{components.ad-banner-slot}` (P3) | Báo cáo, Tài khoản (S24), Sổ › Tuần, Tháng | Banner cố định ngay trên bottom-nav; nội dung cuộn có đệm dưới bằng chiều cao banner. Ẩn khi bàn phím mở, khi S6 phủ, khi tải lỗi; không có ở màn con, hub, form. |
| `{components.ad-interstitial}` (P3) | Sau khi lưu Giao dịch mới từ S11 | Snackbar "Đã lưu" trên màn trước, rồi đôi khi video toàn màn theo tần suất ở §Quảng cáo ở Gói Miễn phí. Đóng video → về đúng màn đó, tiêu điểm như sau Lưu. |
| `{components.ad-rewarded-offer}` (P3) | Trợ lý AI (FR-40) | Người dùng tự chạm mới xem; thưởng chỉ cộng sau khi máy chủ xác nhận. |
| `{components.admin-stat-tile}` (P3) | S56 Quản trị › Tổng quan | Một con số tổng hợp + nhãn + dòng phụ (so với kỳ trước hoặc ngày cập nhật); không chạm được, đọc thành một câu. Chỉ trên trang quản trị (Epic 18). |
| `{components.snackbar}` | Sau Lưu, Xoá, sửa hàng loạt | Một câu trạng thái, thông báo lịch sự cho trình đọc màn hình, tự ẩn sau 4 giây `[ASSUMPTION]`; không chứa hành động bắt buộc. |
| `{components.toggle-switch}` | Cài đặt, S25 | Đổi ngay; với công tắc làm tính lại báo cáo (Carry-over, Chuyển khoản tính như Chi) → `{components.confirm-dialog}` trước. Đọc "bật"/"tắt". "Loại Giao dịch điều chỉnh" của Báo cáo là mục có dấu check trong menu ⋮ của Báo cáo từ Story 4.16 (không còn là công tắc trên màn), giữ theo phiên xem `[ASSUMPTION]`, đọc "đã bật"/"đã tắt". |
| `{components.day-group-header}` | Sổ › Ngày (và danh sách ngày dưới Lịch), S14, S26, S27, Đám tiệc › Chi phí | **Dải ngày** (Story 24.14, Vuong chốt 31/12/2026, thay tiêu đề kiểu Money Manager của Story 4.12): nền nhạt theo chủ đề, ô số ngày màu `primary`, thứ ("Thứ 6", "Chủ nhật", thêm "Hôm nay"; thêm "11/2026" khi danh sách có nhiều tháng), số dư cuối ngày **chỉ con số** (≥ 0 màu Thu, âm màu Chi; dưới thứ ở compact, cạnh thứ ở expanded); căn phải: Thu/Chi (S26/S27: Tiền vào/Tiền ra), bên bằng 0 thì ẩn. Số dư ở Sổ là tài sản ròng của Hộ cuối ngày đó (FR-10), ở S26/S27 là Số dư của Tài khoản tiền; ẩn khi đang tìm/lọc và ở Đám tiệc. Là heading. Thành viên được ghi: chạm cả dải (hoặc Enter/Space) → S11 tab Chi, ngày = ngày đó, giờ = giờ hiện tại (S26/S27 điền thêm Tài khoản tiền); đang chọn nhiều thì không. Người xem, Người ghi tạm khoá: chỉ là heading. Ghi chú theo ngày (`{components.day-note-card}`) ngay dưới (FR-55); chạm dải **không** mở S15. |
| `{components.carry-over-row}` | Sổ › Ngày, Lịch, Tổng kết | "Chuyển từ Kỳ trước", không phải Giao dịch, không chạm được, không có trong Báo cáo/Ngân sách/Tuần/Tháng (FR-54). |
| `{components.calendar-cell}` | Sổ › Lịch | §Accessibility Floor › Lịch. Chạm ô → cách xem Ngày ở ngày đó `[ASSUMPTION, theo MM]`. |
| `{components.period-row}` | Sổ › Tuần, Tháng | Chạm dòng → cách xem Ngày lọc theo khoảng đó `[ASSUMPTION]`. |
| `{components.account-group-header}` + `{components.account-card}` | S24, Home | Tiêu đề nhóm + tổng nhóm (âm: `−`, chữ Chi); thu gọn/mở theo từng Người dùng (FR-7); đọc "đã mở"/"đã thu gọn". Home › Số dư (Story 4.15): mọi nhóm mặc định thu gọn, trạng thái riêng với S24 `[ASSUMPTION]`; nhóm "Đã ẩn" không hiện ở Home. Thẻ: tên + dòng loại + Số dư; tag "Không tính vào tổng", "Tính như Chi" (FR-50). Chạm thẻ → S26 (thẻ tín dụng → S27). |
| `{components.net-worth-chart}` | Đầu S24 | (Story 4.18.) Mặc định là một hàng tóm tắt "Tài sản ròng X · tăng/giảm Y so với Kỳ trước" có chevron; chạm (hoặc Enter/Space) mở biểu đồ tại chỗ, đọc "đã mở"/"đã thu gọn", giữ trong phiên `[ASSUMPTION]`; ít hơn 3 Kỳ dữ liệu: chỉ hàng tóm tắt, không chạm được. Khi mở: một điểm mỗi Kỳ; tài sản ròng, tổng tài sản, tổng nợ (FR-10); dòng tóm tắt bằng chữ (giá trị hôm nay + chênh lệch so với Kỳ trước); không nhãn trục tung — giá trị ở chú giải và "Xem dạng bảng"; chú thích "Chỉ gồm Tài khoản tiền bật Tính vào tổng. Không gồm Tài khoản riêng của người khác." |
| `{components.chart-frame}` / `{components.budget-bar}` | S16, S17, S18, Tổng kết | Một dòng tóm tắt bằng chữ + nút "Xem dạng bảng"; chạm phân đoạn hay chú giải mở cùng nội dung. Danh mục dùng `{colors.chart-1}`..`{colors.chart-8}` ("Khác" luôn `{colors.chart-8}`); cột Thu/Chi dùng `{colors.income}` / `{colors.expense}`; vượt Ngân sách = `{colors.expense}` + chữ. |
| `{components.primary-tabs}` | Báo cáo | Báo cáo · Xu hướng · Ngân sách (UX-Q4). Đổi tab không đổi khoảng đang xem `[ASSUMPTION]`. Mỗi tab là một vùng nội dung có tiêu đề; đọc "tab, 1 trên 3, đã chọn". |
| `{components.segmented-tabs}` | S16; tab Tài khoản (Tài khoản tiền · Quỹ, Story 4.19); vẽ bằng `{components.segmented-control}` từ Calm Layers | S16: Danh mục · Tài khoản tiền · Quỹ · Người tạo (FR-24), đúng thứ tự này. Tab Danh mục chọn **Chi · Thu** bằng ô Chi/Thu của `{components.summary-strip}` ngay trên (Story 4.16; mặc định Chi; FR-24 gồm cả hai), không còn bộ chuyển riêng. Chạm một hàng Danh mục → **mở/gập** hàng đó (Danh mục con; đọc "đã mở"/"đã gập"); xu hướng của Danh mục mở từ hành động "Xem xu hướng" bên trong hàng đã mở → tab Xu hướng lọc theo Danh mục đó. Tab Quỹ: bốn cột Thu · Chi · Nạp vào · Rút ra (FR-24). |
| `{components.settings-row}` | S34, hub "Hộ và Cài đặt" (S20) | (Story 4.18, 4.19.) Hàng "tên / giá trị hiện tại" + chevron; chạm mở sheet chọn một (radio + check; expanded: hộp thoại) hoặc màn con; đổi áp ngay, sheet đóng, tiêu điểm về hàng. Hàng công tắc: chạm cả hàng bật/tắt. Đọc "Ngôn ngữ, Tiếng Việt, nút". Từ Calm Layers các hàng nằm trong `{components.grouped-list}`; chạm, đọc và tiêu điểm không đổi. |
| `{components.empty-state}`, `{components.skeleton}` | §State | Một câu nói danh sách là gì + tối đa một hành động theo Vai trò. Skeleton theo bố cục thật, không spinner toàn màn. |
| `{components.segmented-control}` | Mọi bộ chọn chế độ (Calm Layers): S11 loại, Sổ cách xem, Tài khoản tiền · Quỹ, S16, Ngày / Tháng / Năm, Chi / Thu ở S30 | **Một kiểu, một hành vi:** chạm một đoạn là chọn ngay (không cần xác nhận), núm trượt tới đoạn đó; ←/→ đổi đoạn khi có tiêu điểm; đọc "<tên>, đã chọn, 1 trên 5". Không vuốt ngang để đổi. Không đủ chỗ (compact, 200%) thì cuộn ngang, đoạn đang chọn luôn cuộn vào tầm nhìn. Tab gạch chân (`primary-tabs`) chỉ dùng cho tab cấp trang Báo cáo · Xu hướng · Ngân sách. |
| `{components.grouped-list}` | Cài đặt và mọi màn con, hub, S21, S23, S30, Ngân sách, S12, danh sách Báo cáo, S24 | Tiêu đề nhóm là heading cho trình đọc màn hình (đọc trước các hàng); hàng trong thẻ giữ hành vi của chính nó (`settings-row`, hàng Danh mục, `account-card`…). Hành động của nhóm (nút tonal) nằm cuối thẻ, theo thứ tự đọc sau các hàng. |
| `{components.danger-zone}` | S21 (Rời Hộ, Xoá Hộ), S34 (Xoá tài khoản `[ASSUMPTION]`), S50 (Xoá Đám tiệc, Epic 15), chi tiết Tài khoản tiền và các màn có hành động xoá vĩnh viễn | Nhóm cuối màn, tiêu đề "Vùng nguy hiểm". Mỗi nút vẫn qua đúng hộp thoại xác nhận hiện nay (HV-21); vị trí mới không bỏ bước nào. Không đặt nút phá huỷ ngay cạnh nút chính. Ẩn nút theo Vai trò như hiện nay. |
| `{components.hero-card}` | Home (Period card), đầu S24 (tài sản ròng), đầu S12 | Chỉ hiển thị con số chính; Home: không chạm được, như Period card cũ; S24: chạm (hoặc Enter/Space) mở/gập biểu đồ tài sản ròng tại chỗ như hàng tóm tắt `net-worth-chart` cũ; S12: không chạm được. Thanh tiến độ Kỳ là trang trí, ẩn khỏi trình đọc màn hình. |
| `{components.bottom-action-bar}` | S12 | Xoá (đầu) và Sửa Giao dịch (cuối) dính đáy, trên bottom-nav; cùng quyền và cùng luồng như nút trên thanh trên trước đây (Story 4.17): Sửa mở S11 chế độ sửa, Xoá mở hộp thoại xác nhận rồi đóng S12. Không hiện nút Vai trò không được làm; không có nút nào thì không có thanh. |

### S11 Form Giao dịch

Mở từ [+], nút ghi nhanh, hàng Mẫu, tiêu đề ngày (Sổ › Ngày, S26, S27), widget, nhắc, Sao chép, nút "Trả" ở S27; desktop thêm "+ Ghi giao dịch" trên sidebar, "Giao dịch mới" / "Chuyển khoản" ở đầu trang Book và tiêu đề ngày ở S26, S27. Compact/medium: màn toàn phần có thanh Lưu dính đáy, không có bottom-nav; expanded: `{components.record-form-panel}`. Mockup: [mở từ Mẫu, offline, có trạng thái lỗi](mockups/key-quick-add-mobile.html) · [đủ trường: Chuyển khoản có phí, Chi trên thẻ, picker Danh mục, picker Đích](mockups/key-record-form-transfer-mobile.html).

| Phần | Hành vi |
|---|---|
| Loại | `{components.type-selector}` Chi / Thu / Chuyển khoản (vẽ bằng `{components.segmented-control}` từ Calm Layers). Đổi loại giữ số tiền, ngày, ghi chú; xoá Danh mục khi không hợp loại. |
| Thứ tự trường | (Từ Story 4.17, Ghi chú lên ngay dưới Tài khoản tiền như Money Manager.) `{components.amount-input}` → Danh mục → Tài khoản tiền → Ghi chú (+ chip Tag, Ảnh) → Ngày giờ → trường điều kiện thu gọn. Tab Chuyển khoản: số tiền → Nguồn → ⇄ → Đích → Ghi chú → Ngày giờ → Phí → (Tỷ giá, Số tiền đích khi khác tiền tệ). Mỗi trường một hàng, rộng hết (Danh mục và Tài khoản tiền xếp dọc, không cạnh nhau). Mọi trường có nhãn hiện cố định. |
| Danh mục | `{components.picker-sheet}` biến thể Danh mục: lưới cha → danh sách con, hàng "Chỉ <cha>". Danh mục con tắt (S23) → chỉ cấp cha (FR-12). Danh mục đã ẩn không có. Từ Story 4.17: sheet mở ở ≥ 60% chiều cao màn, kéo lên toàn màn được; có ô tìm khi loại đó có hơn 12 Danh mục. **Sửa Danh mục (Story 20.1; Vuong chốt 13/12/2026, theo Money Manager 4.13.3):** Chủ hộ thấy nút bút chì "Sửa Danh mục" ngay trước "Đóng" trên hàng tiêu đề của sheet (mọi trạng thái của sheet; cả ô "Danh mục phí"; cả bảng chọn Danh mục của S31 Mẫu và S32 Định kỳ); Vai trò khác không có nút. Chạm: sheet đóng, S30 mở **trên** form (compact/medium: màn con của hub; expanded: đẩy route như "Mở Danh mục", `record-form-panel` vẫn còn bên dưới `[ASSUMPTION]`), ở sẵn đoạn Chi hay Thu theo loại đang chọn (Danh mục phí → Chi). Form giữ nguyên mọi trường. Quay lại (nút quay lại, Back, Esc) → bảng chọn cùng loại tự mở lại với danh sách mới; nếu đúng một Danh mục mới của loại đó vừa được tạo thì form chọn sẵn nó `[ASSUMPTION — Claude đề xuất]`, không thì không tự chọn. Không có nút ở Bộ lọc Sổ, sửa hàng loạt, Ngân sách, S50, sửa đề xuất AI `[ASSUMPTION]`. |
| Tự mở Danh mục | (Story 4.17; Vuong chốt 08/12/2026, cho mọi người, không có cài đặt.) Tab Chi hoặc Thu, Danh mục **còn trống**, ô số tiền có số hợp lệ khác 0: khi người dùng **gõ xong** số tiền thì bảng chọn Danh mục tự mở, một lần cho mỗi lần mở form. "Gõ xong" là: chạm "Xong" trên thanh của bàn phím số (thay nút "Ẩn bàn phím số" ở S11; vẫn ẩn bàn phím), hoặc nhấn Enter / Tab trong ô số tiền bằng bàn phím vật lý (cả `record-form-panel`) `[ASSUMPTION: cách nhận biết gõ xong]`. Chọn xong: sheet đóng, tiêu điểm tới trường bắt buộc còn trống kế tiếp, không còn thì tới Lưu. Đóng sheet không chọn: tiêu điểm về ô Danh mục, không tự mở lại. **Không** tự mở khi: Danh mục đã có (Mẫu, Sao chép, sửa Giao dịch, đổi loại vẫn giữ Danh mục), tab Chuyển khoản, số tiền trống/lỗi/bằng 0, người dùng tự chạm một trường khác, hoặc **trình đọc màn hình đang bật** (Flutter `MediaQuery.accessibleNavigation`: TalkBack, Switch Access trên Android; VoiceOver trên iOS khi có app iOS). Bản web không biết trình đọc màn hình có bật không; ở đó sheet tự mở vẫn là hộp thoại giữ tiêu điểm, có tiêu đề được đọc và "Đóng" trả tiêu điểm về ô Danh mục (giới hạn đã biết) `[ASSUMPTION]`. Trên điện thoại số chạm của T1 vẫn là 4 ([+], Xong, chọn, Lưu); cái lợi là ngón cái ở yên vùng bàn phím và bảng chọn đủ cao. |
| Tài khoản tiền | `{components.picker-sheet}` theo nhóm, mỗi hàng tên + Số dư; Quỹ trong nhóm của nó; không có trường Quỹ. Đã ẩn / đã lưu trữ / đã xoá không có (FR-7, FR-13). Chỉ ở **Đích** của Chuyển khoản: nhóm cuối "Tài khoản riêng của Thành viên khác", mỗi Thành viên có Tài khoản riêng một hàng "Tài khoản riêng của Lan", dòng phụ "Ẩn tên Quỹ và Số dư" (HV-17). Ở Đích, Tài khoản tiền đang là Nguồn vẫn có trong danh sách nhưng tắt, đọc lý do "Đang là Nguồn" `[ASSUMPTION câu chữ]`. Picker đóng bằng nút "Đóng", scrim hoặc Back. |
| Ngày giờ | `{components.date-time-field}`: mặc định bây giờ; mở từ tiêu đề ngày: ngày đó (`occurred_on`) + giờ phút hiện tại (chỉ để sắp xếp); ‹ › lùi/tiến một ngày; chạm giá trị mở bộ chọn của hệ thống. |
| Ghi chú | `{components.text-field}` nhiều dòng + `{components.note-suggestion}` (HV-16). ↑/↓ chọn gợi ý, Enter điền, Esc đóng danh sách. |
| Tag, Ảnh, Đám tiệc | `{components.input-chip}` thu gọn cạnh nhau, một chạm để mở; không tính vào 3 thao tác. Ảnh: `{components.photo-thumb}` (HV-12). Đám tiệc chỉ ở tab Thu, Chi; picker và hành vi ở §Đám tiệc (FR-63). |
| Trường điều kiện | `{components.collapsible-field}` mặc định thu gọn, có dòng tóm tắt: **Trả góp** (khi Tài khoản tiền là thẻ tín dụng, HV-1); **Tỷ giá** (khi Tài khoản tiền dùng Tiền tệ phụ, HV-4); **Phí** (tab Chuyển khoản: ô "Số tiền phí" là ô số tiền thường, không mở bàn phím số riêng của form; ô "Danh mục phí" mặc định "Phí" theo FR-14, đổi được tại đây; dòng chú thích "Ghi là khoản Chi của <Nguồn>"; dòng tóm tắt khi thu gọn "Phí 3.300 ₫ · Phí"); **Số tiền đích** (Chuyển khoản khác tiền tệ, HV-4). Mở trường không đổi tiêu điểm khỏi trường đang gõ. |
| ⇄ | `{components.swap-button}`: §Interaction › Đổi chiều. |
| Lưu | Nhãn ghi số tiền đã hiểu "Lưu · 392.000 ₫". Thanh Lưu dính đáy trong tầm ngón cái; khi bàn phím số đang mở, thanh nằm ngay trên bàn phím. Sau Lưu: form đóng, `{components.snackbar}` + thông báo (§Accessibility Floor › Tiêu điểm), dòng mới có pill nếu offline. |
| Bỏ giữa chừng | Back / Esc / ✕ khi đã nhập gì đó → `{components.confirm-dialog}` "Bỏ Giao dịch này?" (Bỏ / Tiếp tục sửa). Esc đóng lớp trong cùng trước (danh sách gợi ý, picker), rồi mới tới form. |
| Bản nháp | Form đang mở được giữ trên máy khi app khoá, khi chuyển app, khi web tải lại hay Android dừng app; mở lại → khôi phục đúng trường, có dòng "Đã khôi phục bản nháp chưa lưu" `[ASSUMPTION]`. Xoá bản nháp khi Lưu, Bỏ hoặc Đăng xuất. Mở có điền sẵn (Mẫu, nút "Trả", tiêu đề ngày, Tài khoản tiền của S26/S27) không mở bản nháp đang giữ; bản nháp của form này thay nó, như khi mở từ Mẫu `[ASSUMPTION]`. |
| Điền sẵn theo ngữ cảnh | (Story 4.12, theo Money Manager.) **Tiêu đề ngày** (Sổ › Ngày, S26, S27): tab Chi, ngày đó, giờ hiện tại. **S26, S27** (chi tiết Tài khoản tiền, gồm Quỹ và thẻ): mọi lối ghi trên màn đó ([+] ở compact/medium, "+ Ghi giao dịch" trên sidebar ở expanded, tiêu đề ngày) điền sẵn Tài khoản tiền đó: Chi/Thu là Tài khoản tiền của Giao dịch; đổi sang Chuyển khoản thì nó là **Nguồn** (Đích để trống); thẻ tín dụng → có trường Trả góp như thường. Tài khoản tiền đã ẩn hoặc Quỹ đã lưu trữ: không điền Tài khoản tiền (không ghi mới vào đó được, FR-7, FR-13), form mở với Tài khoản tiền mặc định như [+] ở nơi khác, không có thông báo; ngày (nếu mở từ tiêu đề ngày) vẫn điền `[Vuong xác nhận 08/12]`. Sổ (S13) đang lọc theo Tài khoản tiền: không điền Tài khoản tiền, chỉ điền ngày `[Vuong xác nhận 08/12]`. Giá trị điền sẵn là giá trị ban đầu: ✕ khi chưa đổi gì đóng ngay, không hỏi "Bỏ Giao dịch này?"; mọi trường sửa được. |
| Offline | `{components.offline-banner}` trung tính dưới thanh trên; không bao giờ là pill amber trên form. Lưu vẫn bật (§State › Offline, đang ghi). |
| Chưa có Tài khoản tiền / Danh mục | §State › Trống: Hộ mới. |
| Người ghi bị hạ Vai trò khi form đang mở | §State › Vai trò đổi khi đang mở. |

## State Patterns

| Trạng thái | Bề mặt | Cách xử lý |
|---|---|---|
| Offline, đang ghi | S11 | Lưu ngay trên máy; form đóng; snackbar "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng."; dòng mới có `{components.pending-pill}`. |
| Offline, đang xem | mọi màn | `{components.offline-banner}`; số liệu từ bộ nhớ máy; mọi cách xem, lọc, báo cáo vẫn chạy (NFR-1). |
| Offline, cần mạng | S1, S3, S4, S35, S8 | "Cần mạng để đăng nhập / tạo Hộ / nhận Lời mời / nhập file" + "Thử lại"; link mời được giữ để mở lại sau. Nút Nhập tắt kèm lý do. |
| Chờ đồng bộ | Home, Sổ, S14, sidebar | Pill trên từng dòng (máy người ghi; ở S14 nằm dưới Danh mục); "N Giao dịch chờ đồng bộ" ở đầu nội dung Home, ngay dưới dải offline, kiểu pending-pill, không chạm được; "N thay đổi chờ đồng bộ" ở cuối sidebar. Số dư và tổng đã gồm thay đổi chờ đồng bộ `[ASSUMPTION]` (UX-Q13). |
| Ảnh chờ tải lên / tải lỗi | S11, S12 | Thu nhỏ có nhãn "Chờ tải"; tự tải khi có mạng (FR-19). Lỗi: nhãn "Chưa tải được" + "Thử lại" trên ảnh đó; Giao dịch vẫn lưu. Vượt giới hạn số ảnh / dung lượng: chặn trước khi thêm, nói giới hạn `[ASSUMPTION số]`. |
| Xung đột sửa offline | S12, dòng, Home | Bản sửa muộn hơn được giữ (FR-15), không hộp thoại chặn. Người có bản sửa **không được giữ** thấy trên dòng đó: "Bản sửa của bạn không được giữ — xem Lịch sử sửa" (tới khi mở S12), và trên Home dòng "N thay đổi cần xem lại" → danh sách lọc các dòng đó; thông báo một lần dạng trạng thái lịch sự. Xoá thắng sửa (FR-15): "Giao dịch này đã bị xoá trên máy khác" + link Thùng rác. |
| Lần đầu tải (có mạng) | Home, Sổ, Báo cáo | `{components.skeleton}` theo bố cục thật; không spinner toàn màn. |
| Web chưa từng mở lúc có mạng | Bản web | Không ghi offline được (FR-21); "Cần mạng cho lần mở đầu tiên". |
| Trống: Hộ mới | Home, Sổ, S11 | Hộ mới có Danh mục mặc định (FR-3) nhưng **chưa có Tài khoản tiền**. Home: Period card với số 0; khối Số dư là `{components.empty-state}` "Chưa có Tài khoản tiền" + "Tạo Tài khoản tiền" (Chủ hộ) / "Chủ hộ chưa tạo Tài khoản tiền" (người khác). S11: bộ chọn Tài khoản tiền trống có "Tạo Tài khoản tiền" (Chủ hộ: mở S25 rồi quay lại với tài khoản vừa tạo đã chọn; Người ghi: "Tạo Tài khoản riêng" hoặc nhờ Chủ hộ); Lưu tắt với lý do "Chọn Tài khoản tiền". Sổ: một câu + nút ghi (không có với Người xem). Không có luồng làm quen (FR-32 là P2). |
| Trống: mọi Danh mục của một loại đã ẩn | S11 | Picker trống: "Không có Danh mục Chi đang dùng" + link S30 (Chủ hộ) / "Nhờ Chủ hộ bật lại Danh mục"; Lưu tắt với lý do. |
| Trống: Hộ chưa có Danh mục của một loại | S30, S11 | Ví dụ Chủ hộ đã xoá hết Danh mục Chi. S30, tab loại đó: `{components.empty-state}` "Chưa có Danh mục Chi" + "Tạo Danh mục" (Chủ hộ) / "Chủ hộ chưa tạo Danh mục" (người khác). S11: picker trống "Chưa có Danh mục Chi" + link S30 (Chủ hộ) / "Nhờ Chủ hộ tạo Danh mục"; Lưu tắt với lý do "Chọn Danh mục". `[ASSUMPTION]` |
| Danh mục đã xoá | Sổ, S12, Lịch sử sửa, báo cáo | Giao dịch của Danh mục đã xoá có chuyển hiện dưới Danh mục nhận ở mọi nơi, không có dấu gì thêm. Danh mục đã xoá không chuyển mà vẫn còn Giao dịch (Tài khoản riêng của người khác, ghi offline trước khi đồng bộ): tên cũ + " (đã xoá)", vẫn tính trong báo cáo dưới tên đó; sửa Giao dịch đó thì phải chọn Danh mục đang dùng. Lịch sử sửa: phiên bản cũ hiện tên Danh mục cũ + " (đã xoá)". Danh mục đã xoá không có trong Thùng rác (FR-12). `[ASSUMPTION]` |
| Trống: kết quả lọc | Sổ, S14 | "Không có Giao dịch khớp." + "Xoá bộ lọc". |
| Trống: Báo cáo không có dữ liệu | S16, S17 | Thẻ tóm tắt với số 0 + `{components.empty-state}` "Không có Giao dịch trong khoảng này"; ẩn biểu đồ; period-selector vẫn dùng được. |
| Trống: Ngân sách chưa đặt | S18, Tổng kết | Chủ hộ: "Chưa đặt Ngân sách cho Kỳ này" + "Đặt Ngân sách"; người khác: "Chủ hộ chưa đặt Ngân sách". |
| Trống: Tài khoản riêng | S29 | "Chưa có Tài khoản riêng" + "Tạo Tài khoản riêng" (Chủ hộ, Người ghi). |
| Trống: tài sản ròng < 3 Kỳ | S24 | (Story 4.18.) Chỉ hàng tóm tắt "Tài sản ròng X", không chevron, không biểu đồ; nhãn đọc thêm "cần ít nhất 3 Kỳ để có biểu đồ". |
| Trống: Mẫu / Định kỳ / Thùng rác / Notes | S31, S32, S33, Notes | Một câu nói danh sách này là gì + nút tạo (nếu Vai trò cho phép). |
| Lỗi lưu / máy chủ từ chối | S11, S12, dòng | Trên dòng đó: gờ lỗi + `{components.field-error}` nêu lý do và cách xử lý; không âm thầm xoá (FR-1). Thông báo một lần dạng trạng thái: "1 thay đổi bị từ chối: <lý do>". Home: gộp vào "N thay đổi cần xem lại". |
| Nhập file: tiến độ, lỗi | S35 | Xem trước: từng dòng lỗi kèm lý do; số dòng hợp lệ; không ghi gì tới khi xác nhận (FR-30, FR-57). Đang nhập: thanh tiến độ xác định "Đang nhập 1.204 / 3.500 dòng", thông báo theo mốc 25%. Mất mạng giữa chừng: "Mất mạng khi đang nhập. Chưa có dòng nào được ghi." + "Thử lại" `[ASSUMPTION: nhập là một lần ghi trọn vẹn]`. File không đọc được / sai định dạng: "File không đúng định dạng <nguồn>" + link tải file mẫu (nguồn `.mmbak`: không có file mẫu; thay bằng câu "Mở Money Manager › Cài đặt › Sao lưu để tạo file .mmbak" `[ASSUMPTION: câu chữ]`). Hộ đã có một lần nhập từ file Excel của Money Manager: xem trước file sao lưu cảnh báo có thể trùng và đề xuất Hoàn tác lần nhập đó trước (Story 9.4). |
| Xuất file | S19 | "Đang tạo file…" (tiến độ không xác định); lỗi: "Không tạo được file" + "Thử lại". Xuất từ dữ liệu trên máy, chạy cả offline `[ASSUMPTION]`. |
| Lời mời hết hạn / đã dùng / bị thu hồi / mã sai | S4 | Nói rõ lý do và "Hỏi Chủ hộ gửi Lời mời mới"; mã sai: "Mã không đúng hoặc đã hết hạn" + nhập lại. |
| Bị xoá khỏi Hộ / Hộ bị xoá khi đang mở | mọi màn | Ở lần đồng bộ kế tiếp: màn thông báo "Bạn không còn trong Hộ Nhà Minh" (hoặc "Hộ Nhà Minh đã bị xoá"). Nếu còn thay đổi chưa đồng bộ của Hộ đó: nêu số, cho "Xuất ra file" các dòng đó hoặc "Bỏ" `[ASSUMPTION]` — không âm thầm xoá (FR-1). Sau khi xác nhận: dữ liệu Hộ đó bị xoá khỏi máy; chuyển sang Hộ khác trong switcher hoặc S3 ("Tạo Hộ" / "Tham gia bằng mã"). |
| Vai trò đổi khi đang mở | mọi màn | Giao diện đổi ngay (nút xuất hiện/biến mất, chip Vai trò đổi), snackbar "Vai trò của bạn giờ là Người xem". Form đang mở (S11, S15, sửa hàng loạt) ở lại với dải "Bạn không còn quyền ghi — không lưu được", Lưu tắt; nội dung giữ tới khi người dùng đóng. Thay đổi chưa đồng bộ bị từ chối → dòng "Lỗi lưu". Chuyển quyền Chủ hộ: chip đổi, không gián đoạn. |
| App bị khoá | S6 | Phủ mọi màn; màn đa nhiệm không hiện số tiền (FR-2). Form đang mở giữ nguyên dưới màn khoá và hiện lại sau mở khoá (§S11 › Bản nháp). Widget không hiện số; nút ghi mở form sau khi mở khoá (FR-22). Quên PIN → đăng nhập lại, giữ dữ liệu chưa đồng bộ (FR-2). |
| Bắt buộc cập nhật | S7 | Màn chặn với nút cập nhật; không ghi được (FR-36). `[ASSUMPTION]` chặn toàn bộ, kể cả xem. |
| Người xem (chỉ đọc) | mọi màn | Không có [+], nút ghi nhanh, "+ Ghi giao dịch" trên sidebar, "Giao dịch mới" / "Chuyển khoản" ở đầu trang Book, chạm tiêu đề ngày (và icon `add_circle` của nó), hàng Mẫu, sửa/xoá/sao chép/chọn nhiều; vẫn xem, tìm, lọc, xuất (FR-5, FR-31). Nút bị **ẩn**, không hiện mờ `[ASSUMPTION]`. |
| Người ghi | S24, S29, S30, S21, S23 | Không có nút quản lý Tài khoản tiền, Quỹ chung, Danh mục, Thành viên, cài đặt Hộ (FR-5); vẫn tạo Tài khoản riêng của mình, Mẫu, Giao dịch định kỳ, Ghi chú theo ngày. Cài đặt Hộ hiện chỉ đọc `[ASSUMPTION]`. |
| Quỹ chung chỉ đọc vì vượt giới hạn Gói | S29, S11 | **Từ P3, không xảy ra ở P1** (§9.1). |
| Đã ẩn / đã lưu trữ | S24, S29, S11 | Không có trong bộ chọn khi ghi; Giao dịch cũ giữ nguyên. Cuối S24 và S29 có nhóm thu gọn "Đã ẩn (N)" / "Đã lưu trữ (N)" để bỏ ẩn / bỏ lưu trữ (Chủ hộ với Tài khoản tiền và Quỹ chung; chủ Quỹ với Tài khoản riêng) (FR-7, FR-13). Tài khoản riêng lưu trữ ẩn danh (người đã rời Hộ): không ai bỏ lưu trữ được (FR-6). |
| Tài khoản tiền đã xoá | S28 | Khôi phục được; Chuyển khoản với phía còn dùng vẫn hiện (FR-7). |
| Quyền thông báo bị từ chối | S34 › Nhắc ghi sổ, S34 › Ghi nhanh, S34 › Thông báo | Công tắc không bật được; dòng giải thích cách cho phép trong hệ thống/trình duyệt. iPhone chưa thêm vào màn hình chính: giải thích phải thêm trước (FR-56). |
| Đăng xuất khi còn thay đổi chưa đồng bộ | S36 | Hộp thoại nêu số Giao dịch chưa đồng bộ; "Đồng bộ rồi đăng xuất" / "Huỷ" (FR-1). Offline: lựa chọn đầu chờ tới khi có mạng `[ASSUMPTION]`. |
| Quảng cáo đang tải / không tải được (P3) | Home, Sổ, Báo cáo, Tài khoản, sau Lưu | Đang tải: không hiện gì, không khung chờ. Không tải được (chặn quảng cáo, offline, không có quảng cáo, lỗi): vị trí đó không có, không chỗ trống, không thông báo; video sau khi lưu bị bỏ qua, người dùng không bao giờ phải chờ. |
| Quảng cáo khi chưa đồng ý / Gói trả phí / trẻ em (P3) | mọi màn | Chưa có đồng ý xử lý dữ liệu (S2): không tải quảng cáo. Mọi quảng cáo không cá nhân hoá (CR-4). Hộ có Gói trả phí, Thành viên trẻ em: không có quảng cáo nào. Bản web chỉ có banner, và không có khi Hộ bật Ăn uống. Hộ không có quảng cáo thì, không có link "Bỏ quảng cáo", không giữ chỗ. Đổi sang Hộ có Gói trả phí hay vừa mua Premium: mọi quảng cáo biến mất ngay ở lần dựng màn kế tiếp. |
| Giao dịch trong Thùng rác | S33 | "Còn N ngày để khôi phục" (FR-14). |

## Interaction Primitives

**Ô số tiền** (`{components.amount-input}`, FR-16, FR-45, FR-11):
- Đơn vị là **đồng**: gõ `350000` = 350.000 ₫; phím `000` để gõ nhanh.
- Tự tính `+ − × ÷`, nhân chia trước, cộng trừ sau: `350000+42000` → "= 392.000 ₫".
- Dấu **− ở đầu** để ghi số tiền âm (hoàn tiền, FR-14): "= −25.000 ₫".
- VND: cả `.` và `,` là phân cách hàng nghìn; tiền tệ có thập phân theo FR-45 (thêm phím dấu thập phân theo Ngôn ngữ giao diện).
- Gõ phép tính ngay sau một phép tính → thay phép tính trước `[ASSUMPTION, theo MM]`. Nhấn giữ ⌫ xoá hết `[ASSUMPTION]`; có cả nút "Xoá hết" trong menu ô để không phụ thuộc nhấn giữ.
- Lưu số đã hiểu, không lưu biểu thức `[ASSUMPTION]`.
- Bàn phím vật lý (mọi nền tảng): chữ số, `+ − * / x`, `,` `.`, Backspace gõ thẳng vào ô. Trên màn cảm ứng không mở bàn phím hệ thống; ô vẫn là ô nhập sửa được với công nghệ hỗ trợ.

Trạng thái lỗi của biểu thức — `{components.field-error}` thay dòng kết quả, thông báo lịch sự sau khi ngừng gõ ~1 giây (không đọc từng phím); Lưu tắt với cùng lý do:

| Trường hợp | Ví dụ | Tiếng Việt | Tiếng Anh |
|---|---|---|---|
| Trống | — | (không báo lỗi) Lưu tắt: "Nhập số tiền" | "Enter an amount" |
| Kết thúc bằng phép tính | `350000+` | "Chưa xong — bỏ dấu + ở cuối hoặc gõ tiếp" | "Incomplete — remove the trailing + or keep typing" |
| Bắt đầu bằng `+ × ÷` | `×5` | "Không thể bắt đầu bằng ×" | "Can't start with ×" |
| Chia cho 0 | `500000÷0` | "Không chia được cho 0" | "Can't divide by 0" |
| Kết quả bằng 0 | `5000−5000` | "Số tiền phải khác 0" `[ASSUMPTION]` | "Amount can't be 0" |
| Vượt giới hạn | rất lớn | "Số tiền quá lớn" `[ASSUMPTION giới hạn]` | "Amount too large" |
| Quá số chữ số thập phân | `1,505` USD | "US$ chỉ có 2 chữ số sau dấu phẩy" | "US$ allows 2 decimal places" |
| Kết quả lẻ ở VND | `100000÷3` | "= 33.333 ₫ (đã làm tròn)" — cảnh báo, không chặn `[ASSUMPTION — UX-Q12]` | "= ₫33,333 (rounded)" |

**Đổi chiều Chuyển khoản** (FR-14): `{components.swap-button}` giữa Nguồn và Đích, một chạm; đọc "Đổi chiều Nguồn và Đích". Khác tiền tệ: đổi cả hai số tiền và đảo tỷ giá `[ASSUMPTION]`. Phí đi theo Nguồn mới. Khi Đích là Tài khoản riêng của người khác (không được ghi Chuyển khoản ra, FR-13): nút tắt, vẫn nhận tiêu điểm, dòng lý do "Không chuyển ra từ Tài khoản riêng của người khác".

**Chọn nhiều / sửa hàng loạt** (FR-52):
- Vào chế độ chọn: nhấn giữ một dòng, **hoặc** hành động "Chọn" trong menu ⋮ của Sổ, **hoặc** hành động tuỳ chỉnh "Chọn nhiều" trên mỗi dòng cho trình đọc màn hình. Expanded: cột ô chọn luôn hiện. Menu ⋮ của Sổ (compact) chứa "Chọn" và "Xuất" (S19); danh sách Ghi chú theo ngày chỉ mở qua cách xem Notes, không có lối tắt trong menu `[ASSUMPTION]`.
- Khi có tìm/lọc: "Chọn tất cả kết quả" chọn cả dòng chưa cuộn tới.
- Chuyển khoản vào/ra Tài khoản riêng của người khác: ô chọn tắt, có lý do "Không sửa hàng loạt được Giao dịch có Tài khoản riêng của Lan" (FR-52).
- Thoát: ✕ trên `{components.batch-action-bar}`, Back, hoặc Esc.

**Nhấn giữ.** Trên dòng Giao dịch = chọn nhiều (có cách khác như trên). Sao chép nằm ở menu S12 (FR-51). Không có hành động nào **chỉ** làm được bằng nhấn giữ, kéo hay vuốt.

**Sắp xếp** (Tài khoản tiền, nhóm, Danh mục): chế độ "Sắp xếp" có tay kéo **và** nút "Lên" / "Xuống" (hoặc menu "Di chuyển tới…") trên mỗi hàng.

**Lọc và tìm** (FR-25): ô tìm theo ghi chú (cả Ghi chú theo ngày), mở bằng 🔍 trên điện thoại, luôn hiện trên desktop (Story 4.14); các trường lọc trong sheet / popover "Bộ lọc", chip đang lọc theo AND; tổng của kết quả cập nhật ngay. Bộ lọc giữ khi chuyển cách xem trong Sổ, không giữ khi rời Sổ `[ASSUMPTION]`.

**Điều hướng thời gian.** `{components.period-selector}` lùi/tiến; ở Sổ và S26/S27 (compact/medium) lướt trái/phải đổi khoảng, trừ lướt bắt đầu trong 32 px sát mép màn (đó là cử chỉ quay lại) và khi đang chọn nhiều (Story 24.14, thay quyết định "không vuốt ngang"); ‹ › luôn làm được cùng việc. Lịch: chạm ngày → Ngày ở ngày đó. Tuần/Tháng: chạm dòng → Ngày lọc theo khoảng đó.

**Không dùng:** kéo để làm mới (dữ liệu tự cập nhật, NFR-2); vuốt dòng để xoá `[ASSUMPTION]`; chuông thông báo trong app (nhắc Giao dịch định kỳ và cảnh báo Ngân sách là P2, FR-28, FR-29); hoạt ảnh chúc mừng.

**Bàn phím trên desktop** (expanded; UJ-3):

| Vùng | Hành vi |
|---|---|
| Bố cục | Landmark: điều hướng (sidebar), nội dung chính; vùng phụ là ngăn form khi mở. Tab đầu tiên là link "Bỏ qua tới bảng Giao dịch". Trong sidebar: household-switcher → "+ Ghi giao dịch" → các mục điều hướng. Thứ tự trong Book (S14, không có bộ chuyển cách xem; từ Story 4.14): nút đầu trang (Xuất · Chuyển khoản · Giao dịch mới; `{components.book-header-actions}`) → khoảng → ô tìm → "Bộ lọc (n)" → chip đang lọc (mỗi chip rồi ✕ của nó) → dải tổng / "Tổng của kết quả" ("Chọn tất cả kết quả") hoặc thẻ tóm tắt theo Tài khoản tiền → thanh chọn nhiều (khi có) → bảng. Thứ tự đọc trùng thứ tự hiển thị. |
| `{components.book-table}` | Bảng dữ liệu thật, có tiêu đề cột. **Một** điểm Tab vào bảng; ↑/↓ đi giữa hàng; Home/End hàng đầu/cuối; PageUp/PageDown. Tiêu điểm theo cả hàng; hàng đọc thành một câu (§Accessibility Floor) và ô đọc kèm tiêu đề cột khi duyệt theo ô. Space bật/tắt ô chọn của hàng; Enter mở S12 trong ngăn bên; Esc bỏ chọn tất cả. Ô chọn ở tiêu đề chọn các hàng đã tải và đọc "Đã chọn N". |
| `{components.batch-action-bar}` | Xuất hiện ngay trên bảng khi ≥ 1 hàng được chọn; Shift+Tab từ bảng tới nó; đọc "Đã chọn N". |
| Chip lọc, Bộ lọc | "Bộ lọc (n)" mở popover: ↑/↓ giữa sáu trường, Enter mở menu của trường; trong menu ↑/↓ di chuyển, Space chọn/bỏ, Esc đóng lớp trong cùng và trả tiêu điểm về chỗ đã mở. Chip đang lọc: Enter/Space mở menu của trường; ✕ là nút riêng "Xoá bộ lọc Danh mục". |
| Form ghi (`{components.record-form-panel}`) | Gõ thẳng vào ô số tiền kể cả phép tính. Enter = Lưu khi tiêu điểm không ở ô ghi chú nhiều dòng; Ctrl/Cmd+Enter = Lưu ở mọi trường. Esc đóng lớp trong cùng trước; form có dữ liệu → hỏi "Bỏ Giao dịch này?". Mở từ bảng thì không rời bảng. Sau Lưu, hàng mới nằm đúng thứ tự ngày, nhận tiêu điểm và có nhãn "Vừa thêm" dưới ngày (không tô nền); nhãn mất khi rời Book hoặc tải lại `[ASSUMPTION]`. |
| Phím tắt | `N` = Giao dịch mới, `/` = tìm, chỉ khi tiêu điểm không ở ô nhập; liệt kê ở menu người dùng › Phím tắt `[ASSUMPTION]`. |
| Tiêu đề ngày (S26, S27) | Mỗi tiêu đề ngày là một điểm Tab (chỉ với Thành viên được ghi); Enter/Space mở `{components.record-form-panel}` với ngày đó và Tài khoản tiền đó; `{components.focus-ring}` quanh cả tiêu đề; đóng form → tiêu điểm về tiêu đề đó (Story 4.12). Từ Story 24.14 chỉ ở compact/medium; ở expanded dải ngày nằm trong bảng, không là điểm Tab (↑/↓ đi qua các hàng), vẫn chạm được. |
| Cuộn | Khi tiêu điểm đổi, phần tử được cuộn ra khỏi vùng dính (cột số tiền dính, thanh trên, thanh Lưu) hoàn toàn. |

## Accessibility Floor

Hành vi. Độ tương phản, focus ring, vùng chạm và trạng thái chọn có token ở `DESIGN.md`. Mục tiêu WCAG 2.2 AA và chuẩn Android / Material; NFR-11 bắt buộc cho luồng ghi (S11) và báo cáo (S16–S18).

**Cỡ chữ và bố cục**
- Cỡ chữ hệ thống tới **200%**: thanh và hàng giãn theo chữ (`minHeight`), nhãn xuống dòng, số tiền không bị cắt hay thu nhỏ khó đọc.
- **S11 ở 200%:** toàn bộ vùng trên thanh Lưu cuộn được (gồm cả bàn phím số); phím số giãn chiều cao, chữ trên phím co tối đa 1.5× nhưng nhãn đọc giữ nguyên, không có chữ số bị cắt; bàn phím số thu gọn được bằng nút "Ẩn bàn phím số" để lộ các trường; thanh Lưu luôn trong màn — từ 175% nhãn bỏ số tiền ("Lưu"), semantics vẫn đọc số tiền; biểu thức dài xuống dòng, dòng kết quả không bao giờ bị cắt. Cần một mock S11 ở 200% trước khi làm.
- **Lịch ở cỡ chữ lớn:** > 130%: mỗi ô chỉ hiện Chi (có dấu) + biểu tượng ghi chú; ≥ 175%: cách xem Lịch hiện thành danh sách ngày theo tuần (mỗi ngày một hàng Thu / Chi / Còn lại) `[ASSUMPTION ngưỡng]`. Tuần / Tháng: ba cột xếp dọc.
- Bottom-nav: nhãn co tối đa 1.3×, không thay bằng chỉ biểu tượng. Thanh trên: chip Vai trò xuống dòng. Pill xuống dòng riêng dưới tiêu đề hàng.
- Chữ dài hơn ~40% (tiếng Anh/Việt) không vỡ bố cục: xuống dòng hoặc cuộn, không cắt.
- Bản web: reflow tới 320 CSS px không cuộn ngang (trừ bảng S14, có cuộn ngang và cột số tiền dính).

**Đọc số tiền** — mọi số tiền có nhãn đọc dựng **từ giá trị**, không từ ký tự hiển thị (TTS đọc `−` và `₫` không ổn định). Nhãn đọc theo Ngôn ngữ giao diện và gắn mã ngôn ngữ đó để chọn đúng giọng.

| Loại | Hiển thị | Đọc (vi) | Đọc (en) |
|---|---|---|---|
| Hàng Chi | `−392.000 ₫` | "Chi 392.000 đồng" | "Expense 392,000 dong" |
| Hàng Thu | `+5.000.000 ₫` | "Thu 5.000.000 đồng" | "Income 5,000,000 dong" |
| Hoàn tiền | `+25.000 ₫` Hoàn | "Hoàn tiền, Ăn uống, 25.000 đồng" — không bao giờ "Thu" | "Refund, Food, 25,000 dong" |
| Thu âm | `−X ₫` Giảm thu | "Giảm thu, <Danh mục>, X đồng" `[ASSUMPTION]` | "Income reversal, <Category>, X dong" |
| Chuyển khoản | `2.000.000 ₫`, Phí −3.300 ₫ | "Chuyển khoản 2.000.000 đồng, Techcombank sang MoMo, phí 3.300 đồng" | "Transfer 2,000,000 dong, Techcombank to MoMo, fee 3,300 dong" |
| Tính như Chi | như Chuyển khoản + tag | "… tính như Chi" | "… counted as expense" |
| Ngoại tệ | `−50,00 US$ ≈ 1.270.000 ₫` | "Chi 50 đô la Mỹ, khoảng 1.270.000 đồng" | "Expense 50 US dollars, about 1,270,000 dong" |
| Tổng Thu / Chi (thẻ, ngày, kết quả lọc, widget) | `+12.000.000 ₫` / `−8.400.000 ₫` | "Thu kỳ này 12.000.000 đồng" / "Chi kỳ này 8.400.000 đồng" | "Income this period 12,000,000 dong" / "Expense this period …" |
| Còn lại | `3.600.000 ₫` / `−1.200.000 ₫` | "Còn lại 3.600.000 đồng" / "Còn lại âm 1.200.000 đồng"; kèm chú thích phạm vi ("không gồm Tài khoản riêng của người khác") | "Remaining 3,600,000 dong" / "Remaining minus 1,200,000 dong" |
| Số dư | `15.000.000 ₫` / `−200.000 ₫` | "Số dư Techcombank 15.000.000 đồng" / "Số dư MoMo âm 200.000 đồng" | "Techcombank balance 15,000,000 dong" / "… minus 200,000 dong" |
| Dư nợ, Số phải trả | `4.500.000 ₫` | "Dư nợ thẻ VIB 4.500.000 đồng"; "Số phải trả 2.500.000 đồng, hạn 15 tháng 12" | "VIB card balance owed 4,500,000 dong" |
| Ngân sách | thanh + số | "Ăn uống: đã chi 4.200.000 trên 5.000.000 đồng, còn 800.000" / "… vượt 300.000 đồng" | "Food: spent 4,200,000 of 5,000,000 dong, 800,000 left" / "… over by 300,000" |
| Ô bảng S14 | `−392.000 ₫` | "Số tiền, Chi 392.000 đồng" (tiêu đề cột + giá trị) | "Amount, expense 392,000 dong" |
| Dòng kết quả ô số tiền | `= 392.000 ₫` | "bằng 392.000 đồng" | "equals 392,000 dong" |
| Ô số tiền (tên + giá trị) | — | "Số tiền, Chi, 350000 cộng 42000, bằng 392.000 đồng" | "Amount, expense, 350000 plus 42000, equals 392,000 dong" |
| Nút Lưu | `Lưu · 392.000 ₫` | "Lưu Chi 392.000 đồng" | "Save expense 392,000 dong" |

**Trình đọc màn hình** (TalkBack, VoiceOver/Safari, trình đọc trên desktop):
- Mỗi phím của `{components.keypad-key}` có nhãn ("cộng", "trừ", "nhân", "chia", "ba số không", "xoá").
- `{components.transaction-row}` đọc thành một câu: loại và số tiền (bảng trên), Danh mục hoặc "Techcombank sang MoMo", Tài khoản tiền, Người tạo, ngày, rồi nhãn phụ ("hoàn tiền", "điều chỉnh", "sắp tới", "có 2 ảnh", "chờ đồng bộ", lý do bị từ chối).
- **Lịch:** mỗi ô ngày là một mục: "Thứ Ba, 24 tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng, có 1 ghi chú"; ngày không có Giao dịch vẫn nhận tiêu điểm: "Thứ Tư, 25 tháng 11, không có Giao dịch"; hôm nay thêm "hôm nay". Di chuyển theo thứ tự đọc (trái → phải, trên → dưới); chạm đúp → "Mở ngày 24 tháng 11". **Tuần / Tháng:** "Tuần 16 đến 22 tháng 11: Thu …, Chi …, Còn lại …".
- **Tiêu đề ngày** (`{components.day-group-header}`): vẫn là heading (nhảy theo heading được), đọc ngày đủ chữ: "Thứ Bảy, 28/11/2026, hôm nay. Thu 0 đồng, Chi 392.000 đồng. Số dư cuối ngày: 6.649.745 đồng" (S26/S27: Tiền vào, Tiền ra, Số dư cuối ngày); với Thành viên được ghi còn là nút, hành động "Ghi giao dịch ngày 28/11/2026" (en "Record a transaction on 28/11/2026" `[Vuong xác nhận 08/12: câu chữ en]`); các phần của dải không đọc riêng. Người xem: chỉ heading.
- **Tài khoản riêng:** người khác: "Tài khoản riêng của Lan, ẩn tên Quỹ và số dư"; trong bộ chọn Đích: "Tài khoản riêng của Lan, ẩn tên Quỹ và số dư, tiền vào Tài khoản nhận tiền mặc định của Lan"; chủ Quỹ: "<tên Quỹ>, Tài khoản riêng, chỉ bạn thấy". Biểu tượng khoá là trang trí (không đọc riêng).
- **Biểu đồ:** đọc dòng tóm tắt; "Xem dạng bảng" mở bảng đọc được; breakdown hai cấp báo "đã mở"/"đã gập".
- **Thông báo trạng thái** (lịch sự, không cướp tiêu điểm): sau Lưu "Đã lưu Chi 392.000 đồng trên máy này, chờ đồng bộ" (online: "Đã lưu Chi 392.000 đồng"); mất / có mạng (một lần); "N Giao dịch khớp" sau khi lọc ổn định; "Đã chọn N"; tiến độ nhập theo mốc; lỗi biểu thức sau khi ngừng gõ; thay đổi bị từ chối / không được giữ (một lần). Dòng "N Giao dịch chờ đồng bộ" chỉ đọc khi N đổi sau một lần lưu hoặc về 0, không đọc liên tục.
- **Tiêu đề và landmark:** Home: "Kỳ này" (dòng đầu Period card, Story 4.13), "Ghi nhanh", "Mẫu giao dịch", "Giao dịch gần đây", "Số dư" (thứ tự từ Story 4.15); Báo cáo › tab Báo cáo: "Tóm tắt" (heading chỉ trong semantics của `summary-strip`, không hiện chữ từ Story 4.16), "Biểu đồ", "Chi tiết theo <tab>"; tab Xu hướng: tiêu đề biểu đồ; tab Ngân sách: "Ngân sách so với thực chi"; Sổ: mỗi tiêu đề nhóm ngày; S24: mỗi tiêu đề nhóm. Desktop: landmark điều hướng / nội dung / ngăn bên.
- **Ngôn ngữ của từng phần:** ở bản tiếng Anh, chuỗi tiếng Việt hiện thay chỗ chưa dịch mang mã `vi` trong semantics. Dữ liệu người dùng đọc bằng giọng của Ngôn ngữ giao diện (giới hạn chấp nhận).
- **Điều khiển bị tắt** (Lưu, ⇄, ô chọn, Nhập offline, công tắc nhắc trên iPhone web) vẫn nhận tiêu điểm và đọc lý do làm gợi ý.
- **Nhãn trường:** mọi trường có nhãn hiện cố định, nhãn đọc trùng chữ hiện (nhãn trong tên).

**Tiêu điểm**
- Thứ tự theo thứ tự đọc; S11 (từ Story 4.17): loại → số tiền → Danh mục → Tài khoản tiền → ghi chú → Tag/Ảnh → ngày → trường điều kiện → Lưu. Bảng Danh mục tự mở (§S11) không bao giờ xảy ra khi trình đọc màn hình bật.
- **S12:** thứ tự tiêu điểm (từ Calm Layers): quay lại → tiêu đề → Sao chép (thanh trên, Story 11.1) → nội dung → Xoá → Sửa Giao dịch (`bottom-action-bar`); nhãn đọc "Sửa Giao dịch", "Sao chép Giao dịch", "Xoá Giao dịch" (Story 4.17).
- **Đầu Sổ ghim:** phần tử nhận tiêu điểm luôn được cuộn ra khỏi vùng ghim (`book-toolbar`) và thanh dưới.
- `{components.focus-ring}` hiện trên mọi phần tử khi dùng bàn phím (desktop, bàn phím rời, switch access).
- **Sau Lưu S11:** form đóng, tiêu điểm về đúng nút đã mở nó ([+], nút ghi nhanh, chip Mẫu, "+ Ghi giao dịch" trên sidebar, "Giao dịch mới" / "Chuyển khoản" ở đầu trang Book, tiêu đề ngày); riêng Book desktop: tiêu điểm vào hàng vừa thêm trong bảng (kể cả khi mở từ sidebar). Đóng không lưu (Esc, ✕, Huỷ): luôn về nút đã mở. Kèm thông báo trạng thái ở trên.
- **Hộp thoại, sheet, ngăn bên:** giữ tiêu điểm bên trong khi mở; đóng → trả về phần tử đã mở. Xoá từ S12: S12 đóng, tiêu điểm tới hàng kế tiếp (hoặc hàng trước nếu là hàng cuối) + snackbar.
- Không có phần tử nhận tiêu điểm nào bị thanh dính (thanh trên, bottom-nav, thanh Lưu, cột số tiền dính) che: cuộn đệm bằng chiều cao vùng dính.

**Vùng chạm và thao tác**
- Vùng chạm ≥ 48dp trên Android và web điện thoại cho mọi phần tử tương tác, kể cả phím số, chip, nút ✕ của chip (vùng riêng), nút ‹ ›, ô chọn; desktop với con trỏ ≥ 24×24 px.
- Mọi cử chỉ có cách khác một chạm: nhấn giữ (§Chọn nhiều), kéo sắp xếp (nút Lên/Xuống), vuốt ảnh (nút Trước/Sau + "Ảnh 2 trên 5", HV-12), vuốt đóng sheet (nút Đóng).
- Hỗ trợ cả dọc và ngang. S11 ở ngang (compact cao thấp): bàn phím số bên phải, các trường bên trái.

**Không chỉ dùng màu**
- Mọi số tiền và **mọi tổng** có dấu `+` / `−` hoặc nhãn: hàng, tổng ngày, ô lịch (Thu luôn ở dòng trên, Chi dòng dưới, cả hai có dấu), dòng Tuần/Tháng (có nhãn cột), Còn lại âm, Số dư âm. Chuyển khoản có "→" và tag; hoàn tiền có tag "Hoàn"; chờ đồng bộ có chữ; Tài khoản riêng có khoá + chữ; trạng thái chọn có chỉ báo hình dạng; công tắc có vị trí núm + dấu check.
- **Màu icon Danh mục** (S34, FR-25; Story 4.21; Vuong chốt 10/12/2026): là trang trí, không mang nghĩa riêng (tên Danh mục và dấu số tiền luôn có). Mọi kiểu đạt 3:1 giữa glyph và vòng ở mọi chủ đề, sáng lẫn tối (DESIGN.md › Colors › Màu icon Danh mục).
- **Màu Thu/Chi tự chọn** (S34, FR-25): chọn từ bộ cặp màu định sẵn, mỗi cặp đạt 4.5:1 (chữ) và 3:1 (biểu tượng) ở cả sáng lẫn tối (DESIGN.md › Colors); không cho Thu và Chi trùng cặp; mỗi cặp hiện xem trước với số mẫu `+5.000.000 ₫` / `−392.000 ₫` ở cả hai chế độ; có "Khôi phục mặc định". Không có bộ chọn màu tự do `[ASSUMPTION]`.

**Khoá app và PIN** (FR-2)
- Thời gian hỏi lại có lựa chọn dài và "Chỉ khi rời app" `[ASSUMPTION danh sách]`. Khoá không làm mất việc đang nhập (§S11 › Bản nháp).
- `{components.pin-pad}`: phím có nhãn chữ số; đã nhập đọc dạng đếm "đã nhập 3 trên 6", không đọc chữ số; sai PIN: chữ "PIN không đúng" + thông báo. "Quên PIN?" → đăng nhập lại (cách không cần nhớ, WCAG 3.3.8). Trên web, ô PIN nhận dán và trình quản lý mật khẩu `[ASSUMPTION]`.

**Chuyển động và rung**
- Tôn trọng cài đặt giảm chuyển động: biểu tượng đồng bộ không quay (luôn tĩnh); skeleton tĩnh (bình thường dừng sau 5 giây); sheet, ngăn bên, chuyển màn dùng mờ dần thay trượt; tắt hiệu ứng thu nhỏ khi nhấn.
- Rung (phím số, Lưu) chỉ bổ sung, theo cài đặt phản hồi chạm của hệ thống, không bao giờ là xác nhận duy nhất.
- Không có hoạt ảnh bắt buộc để hiểu trạng thái. Khi hệ thống bật giảm độ trong suốt / tương phản cao: thanh trên và thanh dưới thành nền đặc.

## Key Flows

Bốn hành trình P1 của PRD §2.3. UJ-4 và UJ-6 là P3, không ở đây. Các luồng P1 không có hành trình nằm ở §Hành vi theo Money Manager.

### UJ-1. Minh chuyển cả nhà từ Money Manager sang trong một buổi tối.

Minh, Chủ hộ, app Android; Lan, Người ghi, iPhone (bản web).

1. Minh cài app, mở S1, chọn "Tiếp tục với Google".
2. S2: đọc màn đồng ý (dữ liệu nhạy cảm, link chính sách), xác nhận.
3. S3: đặt tên Hộ "Nhà Minh", chọn ngày bắt đầu Kỳ = 5, Tiền chính VND → Home của Hộ mới (Danh mục mặc định có sẵn, chưa có Tài khoản tiền).
4. ⚙ › Cài đặt › Nhập (S35) → nguồn "Money Manager — file sao lưu (.mmbak)" → chọn file sao lưu (hoặc nguồn "Money Manager — file xuất Excel" → chọn file Excel đã xuất).
5. Xem trước: số dòng hợp lệ, **3 dòng lỗi** kèm lý do; ánh xạ Danh mục và Tài khoản tiền (một tài khoản MM ánh xạ thành Quỹ chung "Quỹ chi tiêu nhà").
6. Minh sửa ánh xạ Danh mục, chạm "Nhập N dòng" → thanh tiến độ → màn kết thúc hiện danh sách việc cần khai lại (FR-30) — Minh làm sau theo HV-20.
7. ⚙ › Thành viên & Lời mời (S21) → "Tạo Lời mời" → Vai trò Người ghi → bảng chia sẻ của hệ thống → Zalo cho Lan.
8. Lan chạm link trên iPhone → bản web mở S4 → đăng nhập → đồng ý → vào Hộ.
9. **Cao trào:** Home của Lan hiện ngay đúng Số dư các Tài khoản tiền Minh vừa nhập; chip Vai trò ghi "Người ghi".
10. S5 hiện một lần: hướng dẫn "Thêm vào màn hình chính" và vì sao (dữ liệu chưa đồng bộ có thể mất nếu không mở web 7 ngày; nhắc ghi sổ chỉ chạy khi đã thêm). Lan ghim bản web.

Ngoại lệ: file có Danh mục không khớp bộ mặc định → ở bước 5, mỗi Danh mục lạ có hai lựa chọn: tạo mới hoặc gộp vào Danh mục có sẵn; không ghi gì trước khi xác nhận. File không đọc được hay sai định dạng, hoặc mất mạng khi đang nhập → §State › Nhập file (nút Nhập tắt khi offline). Lời mời hết hạn → S4 báo lý do (§State).

### UJ-2. Lan ghi tiền đi chợ dưới hầm siêu thị không có sóng.

Lan, Người ghi, bản web đã ghim trên iPhone, không có mạng. Mockup: [S11 từ Mẫu](mockups/key-quick-add-mobile.html) (bước 3–5), [Home sau khi lưu](mockups/key-home-mobile.html) (bước 2, 6).

1. Lan mở OurMoney từ màn hình chính → S6, nhập PIN.
2. Home hiện từ bộ nhớ máy; dải "Offline · sẽ đồng bộ khi có mạng".
3. Chạm Mẫu "Đi chợ" trong hàng Mẫu → S11 mở với Danh mục "Ăn uống › Đi chợ" và Tài khoản tiền "Quỹ chi tiêu nhà" (Quỹ chung) đã điền; tiêu điểm ở ô số tiền, bàn phím số mở.
4. Gõ `350` `000` `+` `42` `000` (phím `000`) → dòng "= 392.000 ₫" (PRD UJ-2).
5. Chạm "Lưu · 392.000 ₫" → form đóng, snackbar "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng.", tiêu điểm về chip Mẫu "Đi chợ". Từ lúc mở khoá: chạm Mẫu, gõ số, Lưu = 3 thao tác (FR-16; gõ số tính là một thao tác `[ASSUMPTION]`).
6. Dòng mới hiện đầu Giao dịch gần đây với `{components.pending-pill}`; Home: "1 Giao dịch chờ đồng bộ".
7. **Cao trào:** Lan lên khỏi hầm, có mạng → pill biến mất; trên máy Minh, Giao dịch xuất hiện trong vài giây (NFR-2), không cần làm mới.
8. Số dư "Quỹ chi tiêu nhà" cập nhật trên mọi thiết bị.

Ngoại lệ: Minh và Lan cùng sửa Giao dịch này khi cả hai offline → khi đồng bộ, bản sửa muộn hơn được giữ; người có bản sửa không được giữ thấy dòng "Bản sửa của bạn không được giữ" và mở S12 › Lịch sử sửa thấy cả hai phiên bản (FR-15, §State). App tự khoá khi Lan đang gõ → mở khoá xong form vẫn còn nguyên.

### UJ-3. Minh đối chiếu cuối kỳ trên laptop.

Minh, Chủ hộ, bản web desktop; sao kê Techcombank ở tab khác. App không bao giờ thấy sao kê: đối chiếu là so bằng mắt. Mockup: [Book dạng bảng](mockups/key-book-desktop.html) (bước 1–5), [form Chuyển khoản có phí](mockups/key-record-form-transfer-mobile.html) (bước 4, bản mobile), [chi tiết thẻ](mockups/key-credit-card-mobile.html) (bước 6–7), [Báo cáo](mockups/key-period-report-mobile.html) và [Ngân sách](mockups/key-budget-mobile.html) (bước 9, 11).

1. Ngày 4, Minh mở Book (S14) → chip Tài khoản tiền = Techcombank, Kỳ 05/11 – 04/12.
2. Thẻ tóm tắt: Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra · Số dư cuối; `{components.book-table}` theo ngày.
3. So từng dòng với sao kê (↑/↓ trong bảng) → thấy thiếu khoản chuyển 2 triệu sang MoMo ngày 27/11.
4. Nút "Chuyển khoản" → ngăn form: Nguồn Techcombank, Đích MoMo, 2.000.000 ₫, mở "Phí" nhập 3.300 ₫ (Danh mục "Phí"), **ngày đặt lại thành 27/11** → Lưu.
5. Hàng mới nằm đúng thứ tự ngày và nhận tiêu điểm, có pill tới khi đồng bộ; hàng hiện "Phí −3.300 ₫"; thẻ tóm tắt tính lại (phí vào Chi của Techcombank, FR-14).
6. Tài khoản (sidebar) → thẻ tín dụng (S27): Dư nợ, Số phải trả của Chu kỳ sao kê đã chốt, gồm phần của Trả góp tủ lạnh "đã trả 3/6" (gắn sau khi nhập theo HV-1 › Gắn Trả góp).
7. So Số phải trả với sao kê thẻ → "Trả 2.500.000 ₫ từ Techcombank" → S11 tab Chuyển khoản, Nguồn = Tài khoản thanh toán của thẻ (Techcombank), Đích = thẻ, số tiền = Số phải trả, sửa được → Lưu.
8. Ghi Chuyển khoản 5.000.000 ₫ Techcombank → "Quỹ chi tiêu nhà" cho Kỳ mới.
9. Reports › tab Báo cáo (S16): breakdown Danh mục có dòng riêng mang tên Tài khoản tiền bảo hiểm (Chuyển khoản tính như Chi, FR-50) và dòng "Phí"; breakdown Quỹ (Thu · Chi · Nạp vào · Rút ra); rồi tab Ngân sách so với thực chi (S18).
10. **Cao trào:** Số dư Techcombank, MoMo và Dư nợ thẻ trong app khớp ngân hàng, ví và sao kê thẻ; tổng Chi không đếm trùng khoản chuyển.
11. Xuất (S19) → CSV, khoảng = Kỳ này → lưu file. Ngày 5, Kỳ mới tự bắt đầu.

Ngoại lệ: Số dư vẫn lệch mà không tìm ra dòng thiếu → Chủ hộ dùng Điều chỉnh số dư (HV-18). Đang offline → vẫn ghi được, các dòng mới có pill.

### UJ-5. Lan không quên tiền học của Bin.

Lan, Người ghi, điện thoại.

1. ⚙ › Giao dịch định kỳ (S32) → "Tạo" → tab Chi: 3.000.000 ₫, Danh mục "Giáo dục › Học phí", Tài khoản tiền Techcombank, ghi chú "Học phí Bin", lặp mỗi 1 tháng vào ngày 10, cách hiện "vào đúng ngày" → Lưu.
2. (Nhắc ngày 9 là FR-28, P2 — không có ở P1.)
3. Tháng 5, Lan mở S32 › Lần lặp sắp tới → dòng tháng 6.
4. Chạm → "Bỏ qua lần này" → hộp thoại "Chỉ bỏ lần 10/06; chuỗi giữ nguyên" → xác nhận.
5. **Cao trào:** báo cáo tháng 6 không có học phí; lần tháng 7 vẫn nằm trong danh sách sắp tới và tự xuất hiện trong sổ.

Ngoại lệ: Lan muốn đổi số tiền chỉ một lần → "Sửa lần này" (FR-17), chuỗi không đổi. Bỏ qua cũng làm được từ dòng "Sắp tới" trong Sổ khi cách hiện là "từ đầu Kỳ" `[ASSUMPTION]`.

### UJ-7. Minh và Lan lo đám cưới em gái Lan.

Minh (Chủ hộ, laptop), Lan (Người ghi, iPhone web). Thêm 08/12/2026.

1. Minh: ⚙ › Đám tiệc (S48) → "Tạo Đám tiệc" (S50): loại Cưới, tên "Cưới Hà", 20/03/2027, nhà hàng Hoa Sen, Ngân sách 250.000.000 ₫, ba khoản dự kiến → Lưu.
2. Lan trả cọc nhà hàng: S11 tab Chi, 30.000.000 ₫, Danh mục "Hiếu hỉ › Nhà hàng" `[ASSUMPTION: tên Danh mục minh hoạ]`, chip Đám tiệc → "Cưới Hà" → Lưu. Dòng trong Sổ có nhãn "Cưới Hà".
3. Minh: S49 › ⋮ › "Tải file mẫu" → điền 180 Khách mời trong Excel → ⋮ › "Nhập từ Excel" → xem trước báo 2 dòng lỗi (thiếu họ tên) → sửa file, chọn lại → "Nhập 180 Khách mời" → xong.
4. Tối đám cưới: Lan mở S49 › Khách mời › "Thêm Khách mời" → Thêm nhanh: gõ tên, Tiền mừng, chạm quan hệ, "Lưu và thêm tiếp" cho từng phong bì; khách đã có trong danh sách thì chạm hàng, sửa Tiền mừng, Có đến.
5. Sáng hôm sau: Tổng quan báo chênh giữa danh sách và sổ → "Ghi phần chênh vào sổ" → hai khoản Thu "Tiền mừng": tiền mặt vào Tiền mặt, chuyển khoản vào Techcombank.
6. **Cao trào:** Tổng quan: Đã chi 236.000.000 ₫ (còn 14.000.000 ₫ so với Ngân sách), Thu 268.000.000 ₫, Chi 236.000.000 ₫, **Tổng +32.000.000 ₫** (màu Thu); biểu đồ Chi theo Danh mục và Tiền mừng theo quan hệ.
7. Minh: Báo cáo tháng 3 › "Đám tiệc: Không tính Đám tiệc" để xem chi tiêu thường ngày; S49 › ⋮ › "Xuất Excel" gửi bố mẹ.

Ngoại lệ: mất mạng ở bước 3 → nút Nhập tắt "Cần mạng để nhập file"; bước 4 vẫn chạy offline (dòng chờ đồng bộ). Sáu tháng sau bạn của Hà mời cưới → Lan dùng Tra cứu Khách mời ở S48.

### UJ-8. Minh và Lan cùng giảm cân.

Minh (Chủ hộ, Android), Lan (Người ghi, iPhone web). Thêm 13/12/2026 (§Ăn uống).

1. Minh: ⚙ › Ăn uống → S70 "Bật Ăn uống" → màn đồng ý (dữ liệu sức khoẻ, cả Hộ thấy) → "Đồng ý và bật" → trạng thái trống của S61: "Nhập từ Excel" · "Thêm người".
2. "Nhập từ Excel" (S69) → chọn file → app thấy hai người trong file ("Người A", "Người B" trong ví dụ) → ghép người thứ nhất với "Minh (tôi)", người thứ hai với Thành viên "Lan" → ô đồng ý của từng hồ sơ mới → xem trước: 142 Thực phẩm, 196 món, 9 lần cân, 2 dòng lỗi (món không có trong Thực phẩm) → "Nhập 345 dòng" → xong, có "Hoàn tác lần nhập".
3. Trưa: Minh mở thẻ "Hôm nay ăn gì" trên Home → S61 Cả nhà, Bữa trưa: chạm "Cơm gạo lứt" → S62 → "Đã ăn"; chạm "Ức gà áp chảo" → lượng 1 → 1,5 phần → Lưu; nút + → S63 "Món phát sinh" → "Trà sữa" 1 ly → thẻ của Minh chuyển `intake-status-tag` "Vượt mục tiêu".
4. Tối: Lan mở tab Đi chợ (S67) → khoảng "Tối nay + Sáng·Trưa·Phụ mai" → danh sách theo nhóm → "Gửi danh sách" → bảng chia sẻ của iPhone → Zalo → gửi Minh.
5. Minh ở siêu thị (mất sóng): S67 cùng khoảng → đánh dấu "Đã mua" từng dòng (dòng có `pending-pill`) → có sóng lại → dấu hiện trên máy Lan trong vài giây.
6. **Cao trào:** sáng thứ Hai Lan (Người ghi) mở S65, chọn "Lan" → "Ghi cân nặng" 61,8 kg → điểm mới nằm dưới đường kế hoạch, dòng "KH 62,1 kg · đúng hoặc đi trước kế hoạch"; bảng 7 tuần: tuần 2 "Còn dư 1.200 kcal", luỹ kế thâm hụt đủ.
7. Minh hỏi Claude trên claude.ai "lên thực đơn 3 ngày tới cho Lan, đúng mục tiêu, chỉ dùng thực phẩm nhà có" → Claude gọi `list_meal_profiles`, `list_foods`, `propose_meal_plan` → Lan mở app: dải "1 thực đơn đề xuất từ AI" trên S61 → S68 xem từng ngày (1.390 / 1.400 kcal, protein 92 / 90 g) → "Áp dụng".

Ngoại lệ: mất mạng ở bước 1–2 → "Cần mạng để bật Ăn uống / nhập file"; bước 3, 5, 6 chạy offline. Nhập lại file đã sửa → xem trước "196 dòng đã có, bỏ qua; 14 món mới". Đặt mục tiêu quá nhanh ở S66 → đánh giá "Calo theo kế hoạch thấp hơn mức an toàn → đã áp dụng 1.200 kcal; thời gian thực tế ≈ 11 tuần".

## Quyền riêng tư Tài khoản riêng trên mọi bề mặt

Mô hình hiện hành (FR-13) **thay** mọi quyết định cũ về che tên Quỹ trên dòng Thu/Chi. Chủ Quỹ thấy Tài khoản riêng như mọi Tài khoản tiền: Số dư của nó vào tổng nhóm, tổng Số dư và tài sản ròng của **chính người đó**, và Thu/Chi bên trong vào Period card, tổng Sổ, Báo cáo, Ngân sách của chính người đó. Chỉ Tài khoản riêng của **người khác** bị loại; chú thích "Không gồm Tài khoản riêng của người khác" vẫn luôn hiện. "Người khác" gồm **cả Chủ hộ**.

**Nhãn.** Ở mọi chỗ người khác thấy (bộ chọn Đích, dòng Sổ, S12, bảng S14, file xuất), phía Tài khoản riêng ghi **"Tài khoản riêng của <tên Thành viên chủ Quỹ>"** với khoá. "Không có tên" trong PRD §3 / FR-13 nghĩa là **không có tên Quỹ**; tên Thành viên được hiện theo FR-13 (Tài khoản nhận tiền mặc định). Mọi Tài khoản riêng của cùng một người đều hiện cùng một nhãn, nên số Tài khoản riêng không bị lộ. Thành viên đã xoá tài khoản: "Tài khoản riêng của Thành viên cũ".

**Tài khoản nhận tiền mặc định** (FR-13, quyết định 25/11/2026):
- Mỗi Thành viên có Tài khoản riêng chọn một Quỹ làm **Tài khoản nhận tiền mặc định** ở S25 của Quỹ đó (công tắc "Tài khoản nhận tiền mặc định"; bật ở Quỹ này tắt ở Quỹ kia). Tài khoản riêng đầu tiên tự là mặc định.
- Người khác thấy **một** đích mỗi Thành viên; tiền chuyển tới đích đó vào Tài khoản nhận tiền mặc định **tại lúc lưu**. Đổi mặc định sau đó không chuyển các khoản cũ; chủ Quỹ tự chuyển tiếp giữa các Tài khoản riêng của mình.
- Lưu trữ hoặc xoá Quỹ đang là mặc định: nếu còn Tài khoản riêng khác đang dùng, app yêu cầu chủ Quỹ chọn mặc định mới trước khi xác nhận; nếu không còn, Thành viên đó biến khỏi bộ chọn Đích của người khác `[ASSUMPTION — UX-Q23]`.
- Chủ Quỹ thấy khoản nhận được với tên Quỹ thật của mình.

| Bề mặt | Người khác thấy | Không bao giờ thấy |
|---|---|---|
| Sổ (mọi cách xem), S14, Home › Giao dịch gần đây | Chuyển khoản vào/ra: "Techcombank → Tài khoản riêng của Lan" với `{components.private-fund-badge}` | Thu/Chi trong Tài khoản riêng (không có dòng, không có nhãn che) |
| Tổng của Sổ, Period card, Báo cáo, Ngân sách, Carry-over, widget tổng | Con số không gồm Thu/Chi trong Tài khoản riêng của người khác; chú thích "Không gồm Tài khoản riêng của người khác" **luôn** hiện trên các thẻ này | Dòng gộp "Tài khoản riêng" trong breakdown Danh mục hay Quỹ |
| Tài khoản tiền, Quỹ, Home › Số dư, tài sản ròng | Không có dòng Tài khoản riêng của người khác; tổng không gồm Số dư của nó | Tên Quỹ, Số dư, số lượng Quỹ |
| Chi tiết Tài khoản tiền phía bên kia | Chuyển khoản vào/ra Tài khoản riêng vẫn tính vào Số dư phía này | — |
| Bộ chọn Tài khoản tiền (S11) | Chỉ ở **Đích** của Chuyển khoản: "Tài khoản riêng của Lan" (khoá, dòng phụ "Ẩn tên Quỹ và Số dư") | Ở Nguồn, ở Thu/Chi |
| Tìm kiếm, lọc | Không lọc được theo Tài khoản riêng của người khác; kết quả không gồm Thu/Chi bên trong | — |
| S12 Chi tiết, Lịch sử sửa | Chuyển khoản: phía Quỹ là "Tài khoản riêng của Lan" ở mọi phiên bản | Lịch sử sửa của Thu/Chi bên trong |
| **S12 hành động** trên Chuyển khoản chạm Tài khoản riêng của người khác | **Người tạo** của Chuyển khoản **vào**: Sửa và Xoá; Đích khoá ở "Tài khoản riêng của Lan", ⇄ tắt. **Mọi người khác, kể cả Chủ hộ**, với Chuyển khoản vào hay ra: chỉ xem, không có Sửa / Xoá / Sao chép / chọn nhiều, dòng lý do "Giao dịch có Tài khoản riêng của Lan — chỉ Lan hoặc người tạo sửa được". **Chủ Quỹ (Lan)**: đủ hành động trên mọi Giao dịch của Quỹ, kể cả khoản Minh chuyển vào. | — |
| Sao chép, sửa hàng loạt | Bản sao để trống phía Tài khoản riêng (FR-51); ô chọn tắt với Chuyển khoản đó (FR-52) | — |
| Mẫu, gợi ý ghi chú, Giao dịch định kỳ | Người khác không chọn được "Tài khoản riêng của <tên>" làm Đích trong Mẫu (S31) và Giao dịch định kỳ (S32) `[ASSUMPTION — UX-Q21]` | Mẫu / Giao dịch định kỳ của chủ Quỹ dùng Tài khoản riêng; gợi ý ghi chú lấy từ đó |
| Xuất (Excel/CSV/JSON) | Chuyển khoản ghi "Tài khoản riêng của Lan" | Mọi thứ khác của Tài khoản riêng người khác |
| Nhập Excel (FR-57) | Cột Tài khoản tiền chỉ nhận Tài khoản tiền người nhập được xem | — |
| Nhắc, thông báo, widget | — | Tên Quỹ, số tiền |
| Tài khoản riêng lưu trữ ẩn danh (chủ đã rời Hộ / xoá tài khoản) | Như mọi Tài khoản riêng của người khác; không còn trong bộ chọn Đích | Không ai, kể cả Chủ hộ |
| Kết nối AI (MCP) của người khác | Chuyển khoản tới/từ Tài khoản riêng của Lan: "Tài khoản riêng của Lan" | Tên Quỹ, Số dư, Thu/Chi bên trong; đề xuất của Lan |
| Tài khoản vàng, Loại vàng, giá thị trường (S24, S52–S54) | Tài khoản vàng và Loại vàng của Hộ ở sổ chung; giá thị trường là dữ liệu công khai, mọi người đăng nhập đọc; Chuyển khoản vào Tài khoản riêng bằng vàng của Lan: "Tài khoản riêng của Lan" và số tiền phía nguồn, như mọi Tài khoản riêng | Tài khoản riêng bằng vàng và Loại vàng riêng của người khác: tên, đơn vị, giá, số lượng, giá trị quy đổi, Thu/Chi bên trong; không cộng vào tổng tài sản, tài sản ròng, biểu đồ, kể cả với Chủ hộ (Vuong xác nhận 08/12) |
| Đám tiệc (S48, S49, xuất Excel Đám tiệc) | Đám tiệc, Khách mời, khoản Chi/Thu gắn Đám tiệc ở sổ chung; chú thích "Không gồm Tài khoản riêng của người khác" luôn hiện trên tổng kết | Khoản Chi/Thu gắn Đám tiệc trong Tài khoản riêng của người khác (không dòng, không cộng vào tổng) |

## Kết nối AI

- **Bật cho Hộ:** S41 của Chủ hộ có công tắc "Cho phép kết nối AI trong Hộ" (mặc định tắt). Người khác thấy trạng thái, không đổi được. Tắt → mọi kết nối của Hộ ngừng ngay, đề xuất đang chờ vẫn còn để xử lý.
- **Tạo mã:** "Tạo mã kết nối" → đồng ý riêng (lần đầu) → đặt tên ("Claude trên laptop") và hạn dùng (30/90/365 ngày) → `token-reveal`: mã hiện một lần, nút Sao chép, hai đoạn hướng dẫn (Claude Code, Claude Desktop) có sẵn URL máy chủ; đóng sheet là không xem lại được.
- **Danh sách:** mỗi kết nối một hàng: tên, ứng dụng AI, "Dùng lần cuối …", "Hết hạn …"; chạm → Thu hồi (hộp xác nhận). Kết nối OAuth (S43) hiện cùng danh sách với nhãn "claude.ai".
- **Địa chỉ máy chủ và claude.ai (Story 20.2; Vuong chốt 12/12/2026):** mọi chỗ S41 hiện địa chỉ máy chủ (hai đoạn hướng dẫn của `token-reveal`, nhóm claude.ai) dùng `https://mcp-<số dự án>.asia-southeast1.run.app` của môi trường đang chạy; dạng `cloudfunctions.net/mcp` chỉ chạy với mã kết nối, OAuth của claude.ai trả 404 ở đó. Khi Hộ đã bật kết nối AI, S41 có nhóm `{components.grouped-list}` "Kết nối từ claude.ai": hàng địa chỉ (chữ chọn được, không cắt) + nút tonal "Sao chép" (snackbar "Đã sao chép địa chỉ"); ghi chú dưới thẻ: thêm trên claude.ai bản web (Customize › Connectors › Add custom connector), dán địa chỉ, đăng nhập OurMoney và Cho phép ở S43; app Claude trên điện thoại dùng connector đã thêm trên web; tài khoản Claude của tổ chức (Team, Enterprise) có thể bị quản trị viên tắt connector tự thêm, khi đó dùng tài khoản cá nhân `[ASSUMPTION: vị trí, câu chữ, điều kiện hiện]`.
- **Đề xuất:** Home hiện `proposal-banner` "3 đề xuất từ AI đang chờ" khi có; chạm mở S42. Mỗi `proposal-card` ghi rõ hành động (Thêm / Sửa / Xoá), ứng dụng AI, giờ đề xuất; Sửa hiện "trước → sau" theo trường; Xoá hiện Giao dịch sẽ xoá. Xác nhận ghi như S11 (snackbar "Đã lưu"), Bỏ thì thẻ biến mất (Hoàn tác 5 giây). Offline: Xác nhận vẫn chạy (ghi vào outbox như mọi lần ghi); danh sách đề xuất mới cần mạng để tới.
- **Đã đổi sau đề xuất:** thẻ có dòng cảnh báo và bản hiện tại; nút Xác nhận đổi thành "Xem lại rồi xác nhận".
- **Hết hạn / mất quyền:** thẻ quá 7 ngày biến mất; Giao dịch đích đã bị xoá → thẻ báo "Giao dịch không còn" và chỉ có Bỏ.

## Thông báo chung từ OurMoney

Story 12.9, FR-61, AD-29; quyết định của chủ sản phẩm, 08/12/2026. Chủ sản phẩm gửi tin tới mọi người dùng theo hai đường: thông báo đẩy (S47) và banner ở Home. Nội dung giống nhau cho mọi người nên không bao giờ có dữ liệu sổ; giá Gói trả phí thì được ghi. Mọi Vai trò đều nhận, kể cả Người xem và Người ghi tạm khoá.

| Phần | Hành vi |
|---|---|
| Cài đặt › Thông báo (S34) | Một `{components.settings-row}` công tắc "Thông báo từ OurMoney", dòng phụ "Tin mới và ưu đãi từ OurMoney. Không chứa dữ liệu sổ của bạn."; nhóm "Thông báo" ngay sau Ghi nhanh (hoặc sau Nhắc ghi sổ khi nhóm Ghi nhanh ẩn) `[ASSUMPTION: vị trí]`. Theo thiết bị, mặc định bật `[ASSUMPTION]`. Tắt chỉ tắt thông báo đẩy; banner vẫn hiện (đóng bằng ✕). Đổi công tắc khi offline: lưu ngay, đăng ký topic khi có mạng. |
| Quyền | Không xin quyền lúc mở app. Chưa có quyền (Android 13+, trình duyệt): công tắc hiện tắt, dòng "Cần cho phép thông báo để nhận tin từ OurMoney"; chạm bật → luồng xin quyền của HV-23 › Quyền (câu giải thích "OurMoney cần quyền thông báo để gửi tin mới và ưu đãi. Thông báo không chứa dữ liệu sổ của bạn."). Từ chối, hoặc quyền hay kênh "Thông báo chung" bị tắt sau đó: như §State › Quyền thông báo bị từ chối. Safari iPhone chưa thêm vào màn hình chính hoặc iOS < 16.4: công tắc tắt, lý do + cách thêm (như nhắc ghi sổ). |
| S47 Thông báo đẩy | Android: kênh "Thông báo chung" (en "Announcements"), mức quan trọng mặc định `[ASSUMPTION]`, riêng với kênh nhắc và "Ghi nhanh"; tên kênh theo Ngôn ngữ giao diện. Tiêu đề và nội dung do chủ sản phẩm soạn, theo Ngôn ngữ giao diện của máy (mỗi ngôn ngữ một topic). App đang mở: vẫn hiện thông báo như khi ở nền `[ASSUMPTION]`. Web: thông báo trình duyệt, mức cố gắng. |
| Chạm thông báo | Mở app (lạnh, nền hay đang mở; web: đưa tab app lên hoặc mở tab mới cùng origin) tới màn trong danh sách cho phép: Trang chủ, Sổ, Báo cáo, Tài khoản, màn Gói trả phí kèm ưu đãi (P3). Không có hoặc không hợp lệ → Trang chủ. Màn Gói chưa có (trước P3) → Trang chủ, không báo lỗi. Cổng như HV-23 › Cổng khi mở: chưa đăng nhập → S1, chưa có Hộ → S3, khoá app bật → S6 trước. Không bao giờ mở trang web ngoài. |
| Banner ở Home | `{components.announcement-banner}` dưới Period card và banner đề xuất từ AI, trên "Ghi nhanh"; expanded: cột trái, cùng vị trí. Icon `campaign`, tiêu đề, nội dung, nút CTA (khi có nhãn và màn hợp lệ), ✕. Hiện khi: có thông báo hợp lệ, đang trong khoảng bắt đầu–kết thúc (giờ máy), Hộ đang mở thuộc nhóm nhận (mọi người · Hộ ở Gói Miễn phí · Hộ có Gói trả phí; trước P3 mọi Hộ là Miễn phí), chưa bị ẩn trên máy này. Một banner tại một thời điểm; chỉ ở Home. |
| Ẩn, hết hạn | ✕ → banner biến mất ngay, không hiện lại trên máy này với cùng thông báo; thông báo mới (mã mới) hiện lại. Không đồng bộ giữa các máy `[ASSUMPTION]`. Chạm CTA không tự ẩn banner `[ASSUMPTION]`. Hết hạn hoặc bị gỡ → banner biến mất khi Home dựng lại hoặc app trở lại. Offline: dùng cấu hình đã nhận gần nhất; chưa nhận lần nào → không banner. |
| Nội dung | Chữ thường (không HTML, không Markdown, không link); tiêu đề ≤ 60, nội dung ≤ 160, nhãn CTA ≤ 24 ký tự; quá dài hoặc sai → không hiện banner (không hiện nửa vời). Tiếng Anh chưa có → dùng tiếng Việt. Xuống dòng ở cỡ chữ 200% và màn 360, không cắt. |
| Trình đọc màn hình | Banner là một vùng, đọc "Thông báo từ OurMoney. <tiêu đề>. <nội dung>"; CTA là nút theo nhãn; ✕ đọc "Ẩn thông báo". Không phải live region (không ngắt lời khi banner hiện) `[ASSUMPTION]`. Sau ✕, tiêu điểm sang phần kế tiếp ("Ghi nhanh"). Vùng chạm ✕ và CTA ≥ 48. |
| Thống kê | Chỉ khi đã đồng ý (CR-1); chỉ mang mã thông báo: banner hiện, bị đóng, CTA được chạm, thông báo đẩy được mở. |
## Đám tiệc

Thêm 08/12/2026 (FR-62…FR-65, [sprint-change-proposal-2026-12-08-party-book.md](../../sprint-change-proposal-2026-12-08-party-book.md)). Không theo Money Manager (MM không có tính năng này). Các màn S48–S51 vẽ theo Calm Layers (DESIGN §Components, Quy tắc Calm Layers; Epic 19 xong trước Epic 15): nhóm nội dung là `{components.grouped-list}`, nút phụ `button-tonal`, ô nhập lõm, bộ chọn chế độ `{components.segmented-control}`, hành động xoá trong `{components.danger-zone}`. Không thêm tab bottom-nav: lối vào là một mục trong hub **Hộ và Cài đặt** (nút ⚙ trên thanh trên; desktop: mục sidebar "Hộ và Cài đặt"), cộng nhãn Đám tiệc trên dòng Giao dịch và ô Đám tiệc ở S11.

**Đám tiệc trong sổ (Vuong xác nhận 08/12).** Mọi khoản Thu, Chi của Đám tiệc là Giao dịch Thu/Chi thường trên Tài khoản tiền hay Quỹ mà tiền thật sự vào hoặc ra: tính vào Số dư của Tài khoản tiền/Quỹ đó, hiện trong Sổ, S12, S14 và mọi Báo cáo như mọi Giao dịch. Ở các chỗ đó dòng vẫn gọn như dòng thường: Danh mục và ghi chú (chi cho việc gì) như thường, cộng **một** `{components.event-chip}` tên Đám tiệc (đến từ hay chi cho Đám tiệc nào) — không thêm gì khác. Mọi chi tiết (Khách mời, Ngân sách, phân bổ, biểu đồ) chỉ ở S49. Màn Đám tiệc **không bao giờ nói "lời" hay "lỗ"**: chỉ hiện Thu, Chi và Tổng = Thu − Chi có dấu (dương màu Thu, âm màu Chi, 0 trung tính; màu Thu/Chi người dùng chọn, Story 13.1).

**Lối vào.** Mục Đám tiệc (S48) nằm trong hub **Hộ và Cài đặt** (S20), giữa Cài đặt Hộ và Danh mục: compact/medium mở hub bằng nút ⚙ trên thanh trên, expanded bằng mục sidebar "Hộ và Cài đặt" (Story 4.19) `[ASSUMPTION — UX-Q29]`. Route `/household/events` (màn con của hub, UX-DR444). Từ dòng Giao dịch có `{components.event-chip}` (Sổ, S12, S14) chạm nhãn → S49. Không có thẻ Đám tiệc trên Home (giữ Home gọn) `[ASSUMPTION]`.

**S48 Danh sách Đám tiệc.** Thanh trên: tiêu đề "Đám tiệc" + nút tìm (Tra cứu Khách mời). Hai nhóm `{components.grouped-list}`: **Sắp tới** (ngày gần nhất trước) và **Đã qua / Đã xong** (mới nhất trước), tiêu đề nhóm ngoài thẻ. Mỗi hàng `{components.event-card}`, cách nhau bằng đường mảnh trong thẻ. Nút chính "Tạo Đám tiệc" (Chủ hộ, Người ghi; Người xem không có). Menu ⋮: "Tải file Excel mẫu", "Đám tiệc đã xoá". Trống: `{components.empty-state}` "Chưa có Đám tiệc nào." + "Ghi chi phí và Tiền mừng của đám cưới, thôi nôi, tân gia… ở một chỗ." + "Tạo Đám tiệc".

**Tra cứu Khách mời** (trong S48): ô tìm theo tên; mỗi kết quả "Nguyễn Văn An · Bạn chú rể — mừng 500.000 ₫ ở Cưới Hà (20/03/2027)"; chạm mở S49 tab Khách mời đã lọc tên đó. Chỉ tìm Khách mời của Đám tiệc chưa xoá.

**S50 Form Đám tiệc** (màn sửa toàn phần, ẩn bottom-nav; expanded: hộp thoại 560; các trường là ô lõm `text-field` / `amount-input` trong thẻ `{components.grouped-list}`): Loại (chip gợi ý + "Loại khác…" gõ tên) → Tên (gợi ý "<Loại> <tên người>" khi để trống `[ASSUMPTION]`) → Ngày tổ chức (một ngày; "Thêm ngày kết thúc" cho đám nhiều ngày) → Địa điểm → Dịch vụ nhận tiệc và liên hệ (nhiều dòng) → Ngân sách dự kiến (`{components.amount-input}` không bàn phím số riêng, theo Tiền chính) → Khoản dự kiến (danh sách thu gọn: tên, Danh mục, số tiền; "Thêm khoản") → Ghi chú. Lưu offline được. Sửa: cuối form có `button-tonal` "Đánh dấu đã xong" / "Mở lại", rồi nhóm `{components.danger-zone}` "Vùng nguy hiểm" với "Xoá Đám tiệc" (`button-danger-tonal`, cách xa nút Lưu; `{components.confirm-dialog}`: "Xoá Đám tiệc Cưới Hà? 12 Giao dịch đã gắn vẫn ở lại Sổ. Khôi phục được trong 30 ngày.").

**S49 Chi tiết Đám tiệc** (màn con của hub: toàn màn, quay lại, không bottom-nav như mọi màn con của hub; mở từ `{components.event-chip}` cũng vậy). Thanh trên: quay lại + tên Đám tiệc + menu ⋮ (Sửa, Nhập từ Excel, Xuất Excel, Tải file mẫu). Đầu màn: loại, ngày, trạng thái, địa điểm (một dòng, chạm mở đủ thông tin). `{components.primary-tabs}` **Tổng quan · Chi phí · Khách mời** `[ASSUMPTION]` (tab cấp trang như Báo cáo · Xu hướng · Ngân sách, nên giữ tab gạch chân, không phải `segmented-control`; mỗi phần trong tab là thẻ trắng theo Calm Layers):
- **Tổng quan:** `{components.event-summary}` (Thu, Chi, **Tổng = Thu − Chi** có dấu theo màu Thu/Chi; Ngân sách, Còn lại hoặc Vượt, Tiền mừng đã ghi sổ, số Khách mời, số người dự); dòng đối chiếu Tiền mừng khi danh sách Khách mời lệch sổ: "Danh sách Khách mời: 268.000.000 ₫ · Đã ghi sổ: 250.000.000 ₫ · Chênh 18.000.000 ₫" + `button-tonal` "Ghi phần chênh vào sổ" (mở S11 tab Thu với Đám tiệc đã chọn, số tiền chênh, Danh mục Thu đã dùng lần trước cho Tiền mừng của Đám tiệc này — lần đầu để trống; Chủ hộ có thêm "Tạo Danh mục Tiền mừng" trong picker khi Hộ chưa có `[ASSUMPTION]`; có hình thức nhận thì hỏi "Tiền mặt 12.000.000 ₫ · Chuyển khoản 6.000.000 ₫" để ghi hai khoản). Rồi ba `{components.chart-frame}`: Chi theo Danh mục (donut, bảng màu biểu đồ), Ngân sách so với thực chi theo khoản dự kiến (`{components.budget-bar}`, chỉ khi có khoản dự kiến), Tiền mừng theo quan hệ (thanh ngang, nhãn "Bạn chú rể · 42 người · 31.500.000 ₫"). Mỗi biểu đồ có dòng tóm tắt bằng chữ và bảng số liệu đọc được bằng trình đọc màn hình. Nhãn, tóm tắt và câu đọc chỉ dùng Thu, Chi, Tổng (ví dụ "Tổng: dương 32.000.000 đồng", "Tổng: âm 5.000.000 đồng"), không "lời", "lỗ".
- **Chi phí:** danh sách Giao dịch gắn Đám tiệc (cùng khối ngày `{components.day-group}` và `{components.transaction-row}` của Sổ, Story 4.13, gồm cả Thu), tổng Thu/Chi trên đầu; khoản dự kiến chưa có Giao dịch hiện thành hàng mờ "Dự kiến · 120.000.000 ₫" với nút "Ghi vào sổ". Nút `button-tonal` "Ghi khoản chi" mở S11 tab Chi với Đám tiệc đã chọn.
- **Khách mời:** dải tóm tắt (N Khách mời · M người dự · tổng Tiền mừng); ô tìm; `{components.filter-chip}` Quan hệ, Có đến; sắp xếp (Tên · Tiền mừng · Quan hệ · Mới thêm); danh sách `{components.guest-row}` trong một thẻ trắng (cuộn ảo hoá, 1.000 hàng vẫn mượt). Nút "Thêm Khách mời" mở S51. Chạm hàng mở S51 để sửa; nhấn giữ hàng (hoặc menu ⋮ trên hàng ở expanded): Xoá, có Hoàn tác 5 giây.
- Expanded: ba tab thành hai cột (Tổng quan bên trái; Chi phí và Khách mời là tab bên phải); danh sách Khách mời là bảng (Họ tên, Quan hệ, Tiền mừng, Đi cùng, Có đến, Hình thức, Ghi chú) sắp xếp theo tiêu đề cột.

**S51 Form Khách mời** (bottom-sheet; expanded: hộp thoại): Họ tên (gợi ý từ Khách mời các Đám tiệc trước, kèm "đã mừng 500.000 ₫ ở Cưới Hà") → Quan hệ (chip gợi ý theo loại Đám tiệc + quan hệ đã dùng + "Khác…") → Tiền mừng (ô số tiền, phím `000`) → Số người đi cùng (− 0 +) → Có đến (`{components.segmented-control}` Có · Không · Chưa rõ, mặc định Chưa rõ trước ngày tổ chức, Có từ ngày tổ chức `[ASSUMPTION]`) → Hình thức nhận (`{components.segmented-control}` Tiền mặt · Chuyển khoản, chạm lại đoạn đang chọn để bỏ trống `[ASSUMPTION]`) → Quà hiện vật (chữ, tuỳ chọn, chỉ ghi chú, không tính vào Tiền mừng; từ Epic 16 thêm "Mừng vàng": Loại vàng + số lượng, §Vàng) → Ghi chú. **Thêm nhanh:** nút chính "Lưu và thêm tiếp" giữ sheet mở, xoá các ô, giữ quan hệ vừa chọn, đặt tiêu điểm vào Họ tên, đọc "Đã thêm <tên>"; nút phụ `button-tonal` "Lưu". Các ô là ô lõm Calm Layers. Trùng tên trong cùng Đám tiệc → dòng cảnh báo "Đã có Nguyễn Văn An trong danh sách" nhưng vẫn lưu được (hai người trùng tên là chuyện thường).

**Nhập Excel vào Đám tiệc** (từ menu ⋮ của S49 và của S48 khi chọn Đám tiệc đích; cùng bố cục, trạng thái và lỗi của S35, §State › Nhập): "Tải file mẫu" → chọn file → xem trước hai phần **Khách mời** và **Chi phí**: số dòng hợp lệ, từng dòng lỗi kèm lý do (thiếu họ tên, Tiền mừng không đọc được, Số người đi cùng âm, ngày sai, Tài khoản tiền không có hoặc không được dùng), quan hệ mới sẽ thêm, Danh mục và Tài khoản tiền chưa khớp (ánh xạ như S35), số dòng trùng sẽ bỏ qua → "Nhập N Khách mời và M khoản Chi" → tiến độ → kết thúc: số đã nhập + "Hoàn tác lần nhập này". Cần mạng (nút tắt kèm "Cần mạng để nhập file"). Chỉ Chủ hộ và Người ghi.

**Xuất Excel Đám tiệc** (menu ⋮ S49, mọi Vai trò): file `<tên Đám tiệc>.xlsx` gồm sheet Tổng kết, Khách mời, Chi phí (cùng cột với file mẫu, nhập lại được); chỉ chứa Giao dịch người xuất thấy (FR-13). Tạo trên máy, chạy offline.

**S11 và Sổ.** S11 thêm `{components.input-chip}` "Đám tiệc" cạnh Tag, Ảnh (tab Thu, Chi; không có ở tab Chuyển khoản) → picker danh sách Đám tiệc chưa xoá: Sắp tới trước, rồi 5 Đám tiệc gần nhất, có ô tìm; chip khi có giá trị: "Đám tiệc · Cưới Hà". Sổ và S14: trường lọc **Đám tiệc** sau Tag trong sheet / popover Bộ lọc (chọn nhiều; chip chỉ hiện khi đang lọc, Story 4.14). S16: bộ lọc Đám tiệc ở thanh dưới `{components.period-selector}`: "Đám tiệc: Tất cả" / một Đám tiệc / "Không tính Đám tiệc"; khi lọc khác Tất cả, chú thích phạm vi ghi rõ ("Không gồm 18 Giao dịch của Đám tiệc").

**Quyền.** Chủ hộ, Người ghi: tạo, sửa, xoá Đám tiệc và Khách mời, nhập file. Người ghi tạm khoá, Người xem: chỉ xem, xuất; không có nút tạo/sửa/xoá (ẩn, không mờ, như §State).

**Riêng tư.** Khoản Chi gắn Đám tiệc trả từ Tài khoản riêng của Lan: Lan thấy trong S49 và tổng; người khác không thấy dòng đó và tổng không gồm nó; S49 luôn có chú thích "Không gồm Tài khoản riêng của người khác". Danh sách Khách mời cả Hộ thấy.

**Offline.** Tạo, sửa Đám tiệc, Khách mời, Thêm nhanh: ghi vào outbox như mọi lần ghi, dòng có `{components.pending-pill}`. Nhập file cần mạng. Tải file mẫu, xuất chạy offline.

## Vàng và giá thị trường

Thêm 08/12/2026 (PRD §4.18, FR-66…FR-68; spine AD-31). Money Manager không có phần này. Chưa có mockup `[ASSUMPTION]`.

**Tài khoản vàng trong danh sách.** S24 (tab Tài khoản, đoạn Tài khoản tiền): Tài khoản vàng nằm trong nhóm mặc định "Vàng" (một `{components.grouped-list}` như mọi nhóm Tài khoản tiền), mỗi hàng là `{components.gold-account-row}`: tên, số lượng theo đơn vị ("12,5 chỉ"), dòng phụ "≈ 106.500.000 ₫" theo Tiền chính. Tổng nhóm và tổng tài sản cộng giá trị quy đổi hiện hành (FR-67). Home › Số dư: nhóm "Vàng" là một hàng thu gọn như mọi nhóm (Story 4.15), mở ra là các hàng đó. Trình đọc màn hình: "Vàng cưới, 12,5 chỉ, khoảng 106 triệu 500 nghìn đồng".

**Tạo Tài khoản vàng** (S25, loại "Vàng"; Chủ hộ): Tên → Loại vàng (danh sách Loại vàng của Hộ + "Thêm Loại vàng…" mở S54) → Số lượng ban đầu (`{components.quantity-input}` có đơn vị của Loại vàng) → Nhóm (mặc định "Vàng") → Tính vào tổng → Ẩn. Không có trường tiền tệ riêng: Loại vàng là tiền tệ. Không có công tắc "Chuyển khoản tính như Chi".

**S54 Form Loại vàng** (bottom-sheet; expanded: hộp thoại; Loại vàng của Hộ: Chủ hộ, mở từ S25 hoặc S23 › Tiền tệ và vàng; biến thể Loại vàng riêng cho Tài khoản riêng bằng vàng: xem dưới): Tên (≤ 40, gợi ý "SJC miếng", "Nhẫn 9999", "Vàng 18K") → Đơn vị (`{components.segmented-control}`: Chỉ · Lượng (cây) · Gram; khoá sau khi lưu, dòng chú thích "Không đổi được đơn vị sau khi tạo") → Nguồn giá thị trường (danh sách sản phẩm có trong ảnh chụp giá, ví dụ "Vàng miếng SJC", "Nhẫn tròn 9999", + "Chỉ nhập tay") → Giá quy đổi cho 1 đơn vị (`{components.amount-input}` theo Tiền chính; khi đã chọn nguồn và có giá, điền sẵn giá thị trường đổi sang đơn vị đã chọn, kèm `{components.price-freshness}`). Lưu offline được. Sửa: đổi tên, nguồn, giá; không xoá.

**S52 Chi tiết Tài khoản vàng** (biến thể S26, mở trong tab Tài khoản, giữ bottom-nav; route `/accounts/<id>`): đầu màn số lượng lớn `{typography.currency-display}` "12,5 chỉ", dưới là "≈ 106.500.000 ₫" và dòng quy đổi đơn vị "= 1,25 lượng = 46,88 g"; `{components.price-freshness}` "Giá quy đổi 8.520.000 ₫/chỉ · áp dụng 09:15 08/12 · Nguồn: SJC"; khi có giá thị trường khác giá hiện hành: `{components.price-update-banner}` "Giá mới 8.600.000 ₫/chỉ · cập nhật 10:15 08/12" + "Áp dụng" (Chủ hộ) hoặc chỉ dòng thông tin (Vai trò khác). Dưới là phần Ngày/Tháng/Năm như S26: Giao dịch, vào, ra theo **số lượng**, số dư cuối khoảng theo số lượng. Menu ⋮: Sửa, Điều chỉnh số dư (nhập số lượng thực tế khi cân lại), Mua vàng, Bán vàng.

**Ghi Giao dịch bằng vàng** (S11):
- Tab Thu, Chi với Tài khoản tiền là Tài khoản vàng: ô số tiền thành `{components.quantity-input}` (đơn vị "chỉ" bên phải, bàn phím số có dấu thập phân, không có phím `000`); dòng phụ "≈ 17.040.000 ₫"; trường điều kiện **Giá quy đổi** (thay cho "Tỷ giá") thu gọn, điền sẵn giá hiện hành hiệu lực, sửa được cho riêng Giao dịch; nếu giá thị trường khác thì có `{components.input-chip}` "Dùng giá thị trường 8.600.000 ₫" (mọi Vai trò được ghi).
- **Mua vàng** (từ S52 › ⋮ hoặc tab Chuyển khoản): Nguồn là một Tài khoản tiền, Đích là Tài khoản vàng; ba ô số tiền trả · giá cho 1 đơn vị · số lượng nhận, ô nào tính lại ô nào như Chuyển khoản khác tiền tệ (HV-4), nhãn "Giá" thay "Tỷ giá". **Bán vàng** ngược lại. Phí theo tiền tệ nguồn như HV-4.
- Dòng Giao dịch vàng trong Sổ: số lượng theo đơn vị ("+2 chỉ SJC miếng") và dòng phụ "≈ 17.040.000 ₫" theo giá đã lưu; tổng ngày, Kỳ và Báo cáo cộng giá trị theo giá đã lưu (FR-67).

**S53 Sheet "Cập nhật giá"** (Chủ hộ; mở từ S23 › Tiền tệ và vàng › "Cập nhật giá", từ dải trên S24, hoặc từ S52): mỗi hàng một Tiền tệ phụ hoặc Loại vàng: tên, "hiện hành → mới" ("8.520.000 → 8.600.000 ₫/chỉ"), mức đổi ("+0,9%", chữ, không màu Thu/Chi), nguồn, giờ cập nhật; ô chọn mặc định chọn mọi hàng có giá mới; hàng không có giá thị trường hoặc giá cũ hơn 72 giờ không chọn được (dòng lý do). Nút chính "Áp dụng N giá" → snackbar "Đã cập nhật N giá. Giao dịch cũ không đổi." Cuối sheet: `{components.toggle-switch}` "Tự áp dụng giá thị trường" (mặc định tắt) với dòng giải thích "Giá mới tự dùng cho Giao dịch mới và giá trị vàng. Giao dịch đã ghi không đổi." và dòng ghi công nguồn. Vai trò khác Chủ hộ không mở được S53; ở S23 họ thấy danh sách giá chỉ đọc.

**Dải giá mới trên S24** (chỉ Chủ hộ, chỉ khi có ít nhất một giá mới khác giá hiện hành và Tự áp dụng đang tắt — mặc định tắt, Vuong xác nhận 08/12): `{components.price-update-banner}` dưới hàng tài sản ròng, trên nhóm đầu `[ASSUMPTION — UX-Q31]`: "Có giá mới cho 3 mục · cập nhật 10:15" + "Xem" (mở S53). Bỏ qua được ("Để sau", ẩn tới khi có ảnh chụp giá mới hơn). Không thông báo đẩy, không chấm đỏ.

**S23 › Tiền tệ và vàng** (thay "Tiền tệ phụ", vị trí A): hai nhóm `{components.grouped-list}` "Tiền tệ phụ" và "Loại vàng"; mỗi hàng: tên, giá hiện hành, `{components.price-freshness}` (giá thị trường, giờ); Chủ hộ: `button-tonal` "+ Thêm Tiền tệ phụ" trong thẻ "Tiền tệ phụ", `button-tonal` "+ Thêm Loại vàng" (S54) trong thẻ "Loại vàng", và `button-tonal` "Cập nhật giá" (S53) cuối thẻ "Loại vàng". Khi Tự áp dụng bật, hàng ghi "Tự áp dụng · giá 10:15 08/12".

**Độ tươi và offline.** Mọi chỗ hiện giá thị trường ghi giờ cập nhật và nguồn. Cũ hơn 24 giờ: thêm `{components.row-tag}` "Có thể đã cũ" (không màu cảnh báo); cũ hơn 72 giờ: không còn gợi ý "Áp dụng", không tự áp dụng. Mất mạng: dùng ảnh chụp giá trong cache, cùng quy tắc tuổi. Áp dụng giá khi mất mạng vẫn ghi (chờ đồng bộ như mọi cài đặt Hộ, `{components.pending-pill}`). Chưa từng có ảnh chụp giá: không hiện gì về giá thị trường.

**Đám tiệc: quà hiện vật và vàng mừng** (FR-64, Vuong 08/12/2026):
- Epic 15: S51 có ô **Quà hiện vật** (chữ, ≤ 200 ký tự, gợi ý "1 bộ chén", "2 chỉ vàng"), dòng chú thích "Chỉ ghi chú, không tính vào Tiền mừng". `{components.guest-row}` hiện icon `redeem` và chữ quà ở dòng 2. Không vào tổng nào; có trong file Excel (cột "Quà hiện vật").
- Epic 16 (khi Hộ có Loại vàng): S51 thêm **Mừng vàng**: Loại vàng (chọn) + số lượng (`{components.quantity-input}`). Dải tóm tắt tab Khách mời thêm "Vàng: 5 chỉ SJC miếng". S49 Tổng quan có dòng đối chiếu vàng theo **số lượng**: "Vàng theo danh sách: 5 chỉ · Đã ghi vào Tài khoản vàng: 3 chỉ · Chênh 2 chỉ" + "Ghi phần vàng chênh vào sổ" (Chủ hộ, Người ghi) → S11 tab Thu, Tài khoản tiền là Tài khoản vàng của Loại vàng đó (chọn nếu nhiều), số lượng chênh, Đám tiệc, giá quy đổi điền sẵn. Thu và Tổng của `{components.event-summary}` gồm khoản Thu vàng theo giá đã lưu. Không có Tài khoản vàng của Loại vàng đó → nút mở S25 tạo Tài khoản vàng (Chủ hộ) hoặc dòng "Nhờ Chủ hộ tạo Tài khoản vàng" (Người ghi).

**Tài khoản riêng bằng vàng** (Vuong xác nhận 08/12, Q-GOLD-4; FR-66, FR-13). Chủ hộ và Người ghi tạo ở S25 với "Chỉ mình tôi" và loại Quỹ (HV-19); Người xem, Người ghi tạm khoá không. Trường tiền tệ có nhóm "Loại vàng" dưới các tiền tệ: các Loại vàng của Hộ, các Loại vàng riêng của chính mình, và dòng cuối **"Tạo Loại vàng riêng…"** (mọi người tạo được Tài khoản riêng đều thấy, kể cả khi Hộ chưa có Loại vàng nào — Vuong xác nhận 08/12). Chọn Loại vàng thì số dư ban đầu thành `{components.quantity-input}` theo đơn vị của nó. Không có công tắc "Tài khoản nhận tiền mặc định" (Tài khoản nhận tiền mặc định luôn bằng tiền) `[ASSUMPTION]`. Dòng giải thích quyền riêng tư như mọi Tài khoản riêng.
- **S54 biến thể "Loại vàng riêng"** (mở từ "Tạo Loại vàng riêng…" ở S25, hoặc ⋮ › "Sửa Loại vàng riêng" ở chi tiết Quỹ): cùng trường với S54 (tên, đơn vị khoá sau khi lưu, nguồn giá thị trường hoặc "Chỉ nhập tay", giá quy đổi cho 1 đơn vị); tiêu đề "Loại vàng riêng", dòng chú thích có icon khoá "Chỉ bạn thấy Loại vàng này. Người khác, kể cả Chủ hộ, không thấy tên, giá hay số lượng." `[ASSUMPTION câu chữ]`. Lưu offline được, rồi quay về S25 với Loại vàng vừa tạo đã chọn. Không xoá. Loại vàng riêng không hiện ở S23 › Tiền tệ và vàng (cài đặt của Hộ) `[ASSUMPTION]`.
- Trong S29, S24, Home › Số dư và bộ chọn S11 **của chủ Quỹ**: hàng như `{components.gold-account-row}` kèm `{components.private-fund-badge}` biến thể chủ Quỹ: tên, Loại vàng, số lượng ("3 chỉ"), dòng phụ "≈ 25.560.000 ₫" theo giá quy đổi hiện hành hiệu lực của Loại vàng; tổng nhóm, tổng tài sản, tài sản ròng và biểu đồ của chủ Quỹ cộng giá trị đó.
- Chi tiết Quỹ (S26 của Tài khoản riêng) dùng đầu màn của S52: số lượng lớn, "≈ giá trị", dòng quy đổi đơn vị, `{components.price-freshness}` của Loại vàng. Loại vàng của Hộ: chỉ đọc, không "Áp dụng" kể cả khi chủ Quỹ là Chủ hộ (áp giá ở S23/S53). Loại vàng riêng có nguồn giá: khi giá thị trường khác, `{components.price-update-banner}` có "Áp dụng" cho chính chủ Quỹ; không có Tự áp dụng `[ASSUMPTION]`. Menu ⋮ của chủ Quỹ: Sửa, Sửa Loại vàng riêng (chỉ khi Quỹ dùng Loại vàng riêng), Điều chỉnh số dư (số lượng), Mua vàng, Bán vàng. Thu/Chi vàng ở S11 như Tài khoản vàng (`{components.quantity-input}`, Giá quy đổi, "Dùng giá thị trường").
- Quỹ có Loại vàng riêng: trong bộ chọn Đích của Chuyển khoản ra, chỉ có Tài khoản riêng khác của chính mình; muốn đưa ra sổ chung thì Bán vàng sang một Tài khoản riêng bằng tiền trước `[ASSUMPTION]`.
- Người khác, kể cả Chủ hộ: không có hàng, không có số lượng hay giá trị, không cộng vào tổng nào; chỉ thấy Chuyển khoản vào/ra mang nhãn "Tài khoản riêng của <tên>" như §Quyền riêng tư. Chủ hộ đổi giá một Loại vàng của Hộ thì giá trị Tài khoản riêng bằng vàng dùng nó đổi trên máy chủ Quỹ; Chủ hộ không biết Loại vàng đó có Tài khoản riêng nào dùng, và không biết Loại vàng riêng nào tồn tại.

**Quyền.** Chủ hộ: tạo, sửa Tài khoản vàng, Loại vàng của Hộ, áp dụng giá của Hộ, bật Tự áp dụng. Chủ hộ, Người ghi: tạo Tài khoản riêng bằng vàng và Loại vàng riêng cho chính mình, áp giá cho Loại vàng riêng của mình. Người ghi: ghi Thu/Chi/Chuyển khoản vàng, dùng giá thị trường cho riêng Giao dịch. Người xem, Người ghi tạm khoá: xem số lượng, giá trị, giá thị trường của Tài khoản vàng ở sổ chung.

**Trình đọc màn hình.** Số lượng đọc kèm đơn vị đủ chữ ("hai phẩy năm chỉ"); `{components.price-freshness}` đọc "Giá quy đổi 8 triệu 520 nghìn đồng một chỉ, áp dụng 9 giờ 15 ngày 8 tháng 12, nguồn SJC"; dải giá mới là một vùng thông báo lịch sự (polite), không cướp tiêu điểm.

## Ăn uống

Thêm 13/12/2026 (FR-72…FR-79, [sprint-change-proposal-2026-12-13-nutrition.md](../../sprint-change-proposal-2026-12-13-nutrition.md)). Không theo Money Manager (MM không có tính năng này). Vẽ theo Calm Layers (DESIGN §Components, Quy tắc Calm Layers), chỉ dùng token và component có sẵn cộng các component mới ở DESIGN › **Ăn uống (S61–S70)**. Dữ liệu Ăn uống không phải Giao dịch: không hiện ở Sổ, Báo cáo, Số dư.

**Lối vào** `[ASSUMPTION — UX-Q36]`. Mục **Ăn uống** trong hub **Hộ và Cài đặt** (S20) ngay sau Đám tiệc (icon `Symbols.restaurant_rounded`); expanded qua mục sidebar "Hộ và Cài đặt". Route `/household/meals` (tab Hôm nay), `/household/meals/shopping`, `/household/meals/me`, `/household/meals/foods`, `/household/meals/import`, `/household/meals/settings`, `/household/meals/proposal/:id`. Module là màn con của hub: toàn màn, quay lại, **không** bottom-nav, không thêm ô thứ sáu. Module tắt: Chủ hộ thấy mục hub mở S70 (để bật); người khác không thấy mục. Thẻ Home: §IA › Thẻ Ăn uống trên Home.

**Khung module.** Thanh trên: quay lại + "Ăn uống" + menu ⋮ (Thực phẩm · Nhập từ Excel · Cài đặt Ăn uống; Người xem chỉ có Thực phẩm và Cài đặt chỉ đọc). Dưới thanh: `{components.primary-tabs}` **Hôm nay · Đi chợ · Cá nhân** (như S49 và Báo cáo) `[ASSUMPTION — UX-Q37]`; tab nhớ trong phiên.

**S61 Hôm nay.**
- Đầu tab: bộ chọn ngày (nút ‹ › quanh nhãn "Hôm nay, T7 13/12" / "Ngày mai, CN 14/12"; chạm nhãn mở lịch chọn ngày) và `{components.segmented-control}` **Cả nhà · <tên từng người>** (quá 4 người: chip cuộn ngang). Ngày và người chọn được giữ khi đổi tab.
- Dải `{components.proposal-banner}` "1 thực đơn đề xuất từ AI" khi có đề xuất `meal_plan` đang chờ (chỉ người đã nhờ AI thấy, vì đề xuất ở vùng riêng của họ); chạm mở S68.
- **Thẻ người** `{components.intake-card}` (Cả nhà: mỗi người một thẻ ngang cuộn được trên compact, lưới ở medium+; một người: một thẻ đầy): tên, "1.250 / 1.600 kcal" và thanh `{components.budget-bar}` (vượt dùng `overFill`), "Protein 72 / 96 g", `{components.intake-status-tag}` (Đạt mục tiêu · Vượt mục tiêu · Vượt TDEE · Quá ít · Chưa có dữ liệu; luôn có icon + chữ, không chỉ màu), dòng tuần "Tuần 3: 7.800 / 11.200 kcal". Ngày tương lai: nhãn "Kế hoạch" thay "Thực tế".
- **Bữa:** bốn khối `{components.grouped-list}` theo thứ tự Bữa sáng · Bữa trưa · Bữa phụ · Bữa tối, tiêu đề nhóm ngoài thẻ kèm tổng kcal của bữa. Mỗi món một `{components.meal-item-row}`: icon trạng thái bên trái (vòng trống = chưa đánh dấu, `check_circle` = Đã ăn, `cancel` = Không ăn; chạm icon đổi vòng chưa → đã ăn → không ăn → chưa), tên ngắn + cách nấu trong ngoặc, lượng ("1,5 phần", "200 g", "½ quả"), kcal bên phải; Cả nhà: món giống nhau trong cùng bữa gộp một dòng "Ức gà áp chảo · 2 người · 3 phần" và dòng phụ phần từng người; chạm dòng gộp mở danh sách từng người. Món phát sinh có `{components.row-tag}` "Phát sinh"; món Không ăn chữ gạch, kcal mờ.
- Bữa trống: một dòng mờ "Chưa có món · Thêm". Ngày trống cả nhà: `{components.empty-state}` "Chưa có thực đơn cho ngày này" + "Thêm món" + "Chép từ ngày khác".
- Nút **+** (FAB nhỏ góc dưới) mở S63: Chủ hộ/Người ghi đủ hai chế độ; Người xem, Người ghi tạm khoá có hồ sơ gắn với mình chỉ có "Phát sinh hôm nay" cho chính mình (Q-NUT-2); không gắn hồ sơ thì không có nút.
- Module bật nhưng chưa có hồ sơ: `{components.empty-state}` "Bắt đầu với Ăn uống" + "Nhập từ Excel" (chính) + "Thêm người" (S66).

**S62 Sheet món** (`{components.bottom-sheet}`; expanded: hộp thoại 480; Người xem trên món của mình: chỉ trạng thái và lượng, xem §Quyền): tên món, người, bữa, ngày; `{components.segmented-control}` **Chưa đánh dấu · Đã ăn · Không ăn** (món phát sinh: chỉ Đã ăn, ẩn control); ô lượng có nút − / + (bước 0,5; đơn vị g bước 10) và nhãn đơn vị, dòng phụ "≈ 150 g · 248 kcal · 46 g protein" cập nhật theo lượng; "Đổi món" (bộ chọn Thực phẩm); Cách nấu; Ghi chú; `{components.button-danger-tonal}` "Xoá món" (Hoàn tác 5 giây). Lưu ngay khi đóng `[ASSUMPTION]`; chạy offline.

**S63 Thêm món** (`{components.bottom-sheet}` cao; expanded: hộp thoại 560; Người xem: chỉ Phát sinh, người cố định là mình): `{components.segmented-control}` **Phát sinh hôm nay · Lên thực đơn**. Phát sinh: chọn người (mặc định người đang xem, Cả nhà thì hỏi), bữa (mặc định theo giờ), Thực phẩm, lượng → "Thêm" (lưu là Đã ăn). Lên thực đơn: ngày, bữa, chọn **nhiều người** (chip), danh sách món (thêm nhiều dòng Thực phẩm + lượng, lượng gợi ý = khẩu phần gợi ý) → "Thêm vào thực đơn". Bộ chọn Thực phẩm: ô tìm, ⭐ hay ăn trước, nhóm; "Thực phẩm mới" mở form S64. Menu phụ "Chép từ ngày khác": chọn ngày nguồn, người, bữa → chép các món (trạng thái về Chưa đánh dấu, bỏ món phát sinh) `[ASSUMPTION]`.

**S64 Thực phẩm.** Danh sách `{components.food-row}` trong `{components.grouped-list}` theo nhóm: tên, "1 bát = 150 g · 174 kcal/100 g · P 3 g", ⭐. Ô tìm, `{components.filter-chip}` nhóm, chỉ ⭐. Chủ hộ/Người ghi: thêm (icon + trên thanh trên), sửa, xoá (Hoàn tác; đã xoá vẫn hiện "(đã xoá)" ở món cũ), mục "Thực phẩm đã xoá" khôi phục trong 30 ngày. Form (màn sửa toàn phần; expanded: hộp thoại 560): Tên, Tên ngắn, Đơn vị (gợi ý + gõ), Gram mỗi đơn vị (ẩn khi đơn vị g), Kcal/Protein/Carb/Chất béo trên 100 g, Nhóm (gợi ý + gõ), Khẩu phần gợi ý, ⭐ Hay ăn, Cách mua (**Tự nấu – cần mua** · **Mua sẵn – ăn ngoài**), Ghi chú; dòng phụ "Khẩu phần: 261 kcal". Expanded: bảng có cột sắp xếp được.

**S65 Cá nhân.** Đầu tab: chọn người (`{components.segmented-control}` hoặc chip). Thứ tự các thẻ:
1. **Mục tiêu** (thẻ `{components.grouped-list}`): ★ "Mục tiêu mỗi ngày 1.600 kcal" (chữ lớn), mục tiêu tuần, TDEE, BMR, BMI + nhãn, protein / chất béo / carb (g), thâm hụt/ngày và /tuần, tốc độ (kg/tuần), ngày dự kiến đạt, số tuần nếu ăn đúng mục tiêu, số tuần tối thiểu khuyến nghị; dòng **Đánh giá** (icon `check_circle` hoặc `warning` + câu của FR-73); chú thích "Công cụ ước tính, không thay thế tư vấn y tế." Nút "Sửa hồ sơ" (S66).
2. **Cân nặng:** `{components.weight-chart}` (cân thực tế là điểm, đường cân kế hoạch liền, đường mục tiêu đứt; trục ngày; "Xem dạng bảng"); nút "Ghi cân nặng" (Chủ hộ/Người ghi với mọi hồ sơ; Người xem, Người ghi tạm khoá chỉ trên hồ sơ của mình, Q-NUT-2) (sheet: ngày mặc định hôm nay, kg một số lẻ, ghi chú); danh sách lần cân mới nhất trước: ngày, kg, "KH 62,1 kg · đúng hoặc đi trước kế hoạch" / "chậm hơn kế hoạch 0,6 kg"; chạm để sửa, xoá.
3. **Thâm hụt:** luỹ kế đạt / cần đến hôm nay, ước đã giảm (kg); `{components.chart-frame}` cột thâm hụt theo tuần (đạt so với cần) có "Xem dạng bảng".
4. **Bảng 7 tuần** `{components.nutrition-week-table}` (FR-77): compact là danh sách thẻ tuần gập được (mỗi thẻ: "Tuần 2 · 20/12–26/12", kế hoạch / thực tế kcal, "Còn dư 1.200 kcal" hoặc "Vượt 300 kcal – cần bù", ngày vượt mục tiêu, thâm hụt đạt / cần, ước giảm, cân KH cuối tuần, cân TB thực tế, protein TB/ngày); medium+ là bảng cuộn ngang với cột đầu ghim; hàng cuối "Cả kế hoạch". Nút ‹ › xem 7 tuần trước / sau.
- Người chưa có hồ sơ: `{components.empty-state}` "Chưa có hồ sơ" + "Thêm người".

**S66 Form Hồ sơ** (màn sửa toàn phần; expanded: hộp thoại 560). Nhóm **Người:** Tên hiển thị; Gắn với (Thành viên chưa có hồ sơ · "Không dùng app"). Nhóm **Cơ thể:** Giới tính (segmented Nam · Nữ), Tuổi, Chiều cao (cm), Cân nặng bắt đầu (kg), Mức vận động (5 lựa chọn kèm hệ số và một câu mô tả). Nhóm **Kế hoạch:** Ngày bắt đầu, Cân nặng mục tiêu, Thời gian (tuần), Mức calo tối thiểu (để trống = mặc định theo giới tính, hiện mặc định làm gợi ý), Dung sai (%), Protein (g/kg), Chất béo (%). Dưới form, `{components.intake-card}` xem trước ★ mục tiêu và Đánh giá cập nhật khi gõ. Tạo mới: ô `{components.checkbox}` đồng ý (bắt buộc; FR-73; chữ đổi theo "chính mình" / "người khác" / trẻ em "Tôi là cha mẹ hoặc người giám hộ và đồng ý") → "Lưu" cần mạng ("Cần mạng để lập hồ sơ"). Sửa: offline được. Menu ⋮: "Bắt đầu chặng mới từ lần cân gần nhất" (hộp xác nhận); `{components.danger-zone}` "Xoá hồ sơ" (xoá mềm, Hoàn tác) và "Xoá hẳn hồ sơ và dữ liệu" (hộp xác nhận gõ tên; cần mạng; Chủ hộ hoặc chính người đó).

**Thông báo hồ sơ cho người được gắn:** lần đầu một Thành viên mở module khi có hồ sơ gắn với mình do người khác lập: `{components.bottom-sheet}` "Hồ sơ ăn uống của bạn do Minh lập. Cả Hộ thấy cân nặng và thực đơn của bạn." + "Đã hiểu" + "Xem hồ sơ" + (nếu muốn) "Xoá hẳn hồ sơ" `[ASSUMPTION]`; nhớ theo máy.

**S67 Đi chợ.**
- Đầu tab: `{components.filter-chip}` khoảng (một dòng cuộn ngang): **Tối nay + Sáng·Trưa·Phụ mai** (mặc định) · Tối nay + Sáng mai · Cả ngày hôm nay · Cả ngày mai · Cuối tuần (T7 + CN) · Tuỳ chọn…; dòng phụ ghi khoảng cụ thể "Tối T7 13/12 → Phụ CN 14/12". Tuỳ chọn mở sheet: Từ (ngày + bữa) → Đến (ngày + bữa); khoảng ngược báo lỗi tại chỗ. Ngày gốc: chạm dòng phụ đổi ngày gốc (mặc định hôm nay).
- `{components.segmented-control}` **Theo nhóm · Theo bữa**.
- **Theo nhóm:** mục "Cần mua" — mỗi nhóm Thực phẩm một `{components.grouped-list}`; mỗi dòng `{components.shopping-row}`: `{components.checkbox}` Đã mua, tên, tổng lượng ("3 phần · 450 g", "600 g"), dòng phụ phần từng người ("Minh 2 · Lan 1"); dòng đã mua chữ mờ gạch, xuống cuối nhóm `[ASSUMPTION]`. Đầu danh sách: "Đã mua 5/12". Mục **Mua sẵn / ăn ngoài** cuối danh sách, cùng dòng nhưng không có ô Đã mua `[ASSUMPTION — UX-Q39]`.
- **Theo bữa:** mỗi bữa trong khoảng một thẻ: món, lượng nấu cho cả nhà và phần từng người (như phần nấu theo bữa của file Excel).
- Thanh dưới cố định: "Gửi danh sách" (`{components.button-tonal}`) và menu ⋮ "Bỏ hết dấu đã mua" (hộp xác nhận).
- Người xem, Người ghi tạm khoá: thấy dấu, ô Đã mua tắt (không ẩn, có chú thích "Chỉ xem") `[ASSUMPTION]`.
- Khoảng trống: `{components.empty-state}` "Không có món nào cần mua trong khoảng này".
- **Gửi danh sách** `[ASSUMPTION: định dạng]`: chữ thuần, ví dụ:
  ```
  🛒 Đi chợ: Tối T7 13/12 → Phụ CN 14/12
  Thịt - Cá - Trứng
  ☐ Ức gà: 3 phần (450 g)
  ☑ Trứng gà: 4 quả
  Rau củ
  ☐ Bông cải xanh: 300 g
  Mua sẵn / ăn ngoài
  • Bánh mì: 2 ổ
  — Gửi từ OurMoney
  ```
  Android: bảng chia sẻ của hệ thống (chọn Zalo). Web: Web Share API khi có; không có thì chép vào bộ nhớ tạm + snackbar "Đã chép danh sách — dán vào Zalo". Chạy offline.

**S68 Thực đơn đề xuất từ AI** (màn toàn phần; expanded: hộp thoại rộng 720). Đầu: người, khoảng ngày, ứng dụng AI, giờ đề xuất, chế độ ("Thêm vào thực đơn" / "Thay các món chưa đánh dấu"). `{components.meal-plan-preview}`: mỗi ngày một thẻ: tổng kcal / ★ mục tiêu và protein / mục tiêu kèm `{components.intake-status-tag}` (tính như FR-75 trên thực đơn sau khi áp dụng), các bữa và món; món sẽ bị thay hiện gạch với nhãn "Sẽ thay". Ghi chú của AI (nếu có) trong khung trích. Thanh dưới: "Áp dụng" (chính) · "Bỏ". Thực phẩm/hồ sơ không còn → dòng cảnh báo, chỉ có Bỏ. Người xem, Người ghi tạm khoá không có Áp dụng, kể cả cho hồ sơ của mình. Áp dụng chạy offline; sau đó snackbar "Đã thêm 21 món" + "Xem" (mở S61 ngày đầu).

**S42 Đề xuất từ AI** thêm loại thẻ "Thực đơn 3 ngày cho Lan · 21 món" (`{components.proposal-card}`), chạm mở S68; Xác nhận tất cả bỏ qua thẻ thực đơn.

**S69 Nhập Excel Ăn uống** (cùng bố cục, trạng thái và lỗi của S35, §State › Nhập). Bước: (1) "Chọn file .xlsx" (chú thích "File không rời máy bạn"; định dạng: `docs/nutrition-excel-format.md`); (2) **Ghép người:** mỗi người tìm thấy trong file (theo tên sheet) một hàng: tên trong file → bộ chọn "Hồ sơ có sẵn · Hồ sơ mới gắn với <Thành viên> · Hồ sơ mới không gắn ai · Bỏ qua người này"; hồ sơ mới có ô đồng ý như S66; (3) **Xem trước:** Thực phẩm mới / đã có / khác số liệu (lựa chọn "Giữ bản trong app" mặc định · "Cập nhật theo file"), số món mới và đã có theo người, số lần cân, trường hồ sơ đọc được, danh sách dòng lỗi (sheet, hàng, lý do); (4) "Nhập N dòng" → tiến độ → kết quả + "Hoàn tác lần nhập" (cũng ở S70 › Lần nhập). Cần mạng; mất mạng giữa chừng → chạy tiếp được, không trùng.

**S70 Cài đặt Ăn uống** (màn con, `{components.grouped-list}` + `{components.settings-row}`): **Module** — `{components.toggle-switch}` "Bật Ăn uống cho Hộ" (Chủ hộ; bật lần đầu mở **màn đồng ý**: tiêu đề "Dữ liệu sức khoẻ của gia đình", các ý của FR-72, liên kết chính sách bảo mật, "Đồng ý và bật" · "Để sau"; cần mạng); **AI** — "Cho AI đọc và đề xuất thực đơn" (Chủ hộ; tắt khi kết nối AI của Hộ tắt, kèm lối sang S41); **Người** — danh sách hồ sơ (mở S66), "Thêm người"; **Lần nhập** — các lần nhập với "Hoàn tác"; **Hồ sơ đã xoá** — khôi phục trong 30 ngày. Người khác Chủ hộ thấy công tắc chỉ đọc.

**Quyền.** Chủ hộ, Người ghi: mọi thao tác ghi. Người xem, Người ghi tạm khoá (`[ASSUMPTION]`: tạm khoá như Người xem) — **tự ghi cho mình** (Vuong chốt 13/12/2026, PRD Q-NUT-2): trên các món của hồ sơ gắn với chính mình, icon trạng thái chạm được như mọi người và S62 mở với trạng thái và lượng (không Đổi món, Cách nấu, Ghi chú; Xoá món chỉ với món phát sinh của mình `[ASSUMPTION]`); nút + chỉ "Phát sinh hôm nay" cho mình; "Ghi cân nặng" trên hồ sơ của mình. Món của người khác: icon tắt kèm chú thích "Chỉ sửa được món của bạn"; Người xem không gắn hồ sơ: icon tắt kèm "Chỉ xem". Không sửa hồ sơ và mục tiêu (kể cả của mình `[ASSUMPTION]`), Thực phẩm, dấu Đã mua `[ASSUMPTION]`, không nhập file, không áp dụng đề xuất AI; các nút đó ẩn (như §State).

**Offline.** Đánh dấu, sửa, thêm món, ghi cân, Đã mua, sửa hồ sơ, Thực phẩm: chạy offline, dòng có `{components.pending-pill}`. Bật module, lập hồ sơ (đồng ý), nhập file, xoá hẳn, nhận đề xuất AI: cần mạng ("Cần mạng").

**Định dạng số** (vi; en dùng dấu ngược lại): kcal số nguyên có dấu chấm nghìn "1.250 kcal"; gram số nguyên "96 g"; kg một số lẻ "68,4 kg" (bảng tuần hai số lẻ "≈ 0,35 kg"); lượng món tối đa một số lẻ, 0,5 hiện "½" khi đơn vị không phải g; ngày "T7 13/12". Formatter tạo một lần (docs/riverpod-guide.md).

**Riêng tư và an toàn.** Mọi màn có mục tiêu hoặc đánh giá ghi "Công cụ ước tính, không thay thế tư vấn y tế." Không gửi tên món, lượng, kcal, cân nặng vào Analytics, log, báo lỗi (AD-35). Không có thông báo đẩy ở P1.

**Cỡ màn.** Compact: một cột, thẻ người cuộn ngang. Medium (Galaxy Fold mở, iPad dọc): nội dung tối đa 680 ở giữa như các màn khác; thẻ người thành lưới 2 cột; S64 và bảng tuần dạng bảng. Expanded (iPad ngang, máy tính): S61 hai cột (thẻ người và tuần bên trái 360, bữa bên phải); S65 hai cột (Mục tiêu + Cân nặng | Thâm hụt + Bảng 7 tuần); S67 hai cột (danh sách | Theo bữa); sheet thành hộp thoại. Galaxy Fold gập (≈ 280–320dp) và 320 px chữ 200%: không tràn (`layout_stress_test`), dòng món xuống hai dòng, số kcal không bị cắt.

## Quảng cáo ở Gói Miễn phí (P3)

FR-35, FR-40, AD-32, Epic 17; Vuong chốt vị trí và tần suất 11/12/2026 từ mockup [free-plan-ads](mockups/free-plan-ads.html) (sprint-change-proposal-2026-12-11-ads.md). App mobile (Android; iOS khi có); bản web chỉ có banner (AdSense, Vuong 29/12/2026, Story 17.6). Chỉ Hộ ở Gói Miễn phí, không bao giờ với Thành viên trẻ em. Phần riêng của OurMoney, không theo Money Manager. Mockup dùng tên tab cũ ("Tổng quan", "Thêm"); spine này thắng. Mọi con số dưới đây là mặc định, chỉnh từ xa được (FR-36, AD-32).

| Phần | Hành vi |
|---|---|
| Màn **không bao giờ** có quảng cáo | S11 (form ghi, bàn phím số, máy tính, bảng chọn Danh mục, Tài khoản tiền, Đích), S12, mọi form và màn sửa toàn phần, hub "Hộ và Cài đặt" và màn con, S1–S9, S35 (nhập file), Lịch, Tổng kết, Notes của Sổ `[ASSUMPTION]`, S26, S27, Trợ lý AI (trừ lời mời video có thưởng). Không quảng cáo khi mở app, khi chuyển tab, khi rời app. |
| ① Home | Một `{components.ad-native-card}` ngay dưới "Giao dịch gần đây", trên "Số dư"; expanded hai cột: cuối cột trái. Không bao giờ ở trên Period card, "Ghi nhanh" hay "Giao dịch gần đây". Chỉ hiện khi quảng cáo đã tải xong lúc Home dựng; tải xong muộn hơn thì để lần mở Home sau, không chèn giữa lúc người dùng đang nhìn `[ASSUMPTION]`. |
| ② Sổ › Ngày | `{components.ad-native-card}` giữa hai khối ngày: sau khối ngày có Giao dịch thứ 8, 16, 24 của Kỳ đang xem (đếm từ trên xuống theo thứ tự hiện), tối đa 3 thẻ mỗi Kỳ; Kỳ có ít hơn 8 ngày có Giao dịch thì không có thẻ `[ASSUMPTION]`. Không bao giờ trong một khối ngày, không trên `book-toolbar`. Kết quả tìm, lọc và chọn nhiều: không có thẻ `[ASSUMPTION]`. Thẻ không có số tiền, icon Danh mục hay tổng ngày, không chọn được, không tính trong tổng. |
| ③ Banner | `{components.ad-banner-slot}` ngay trên bottom-nav ở Báo cáo (ba tab), Tài khoản (S24, cả đoạn Tài khoản tiền và Quỹ để không nháy khi đổi đoạn `[ASSUMPTION]`), Sổ › Tuần và Tháng (danh sách Kỳ `[ASSUMPTION: "Danh sách Kỳ" của mockup]`). Ẩn khi bàn phím mở (ví dụ ô tìm), khi S6 phủ, khi chọn nhiều (thanh `batch-action-bar` thay bottom-nav); hiện lại khi các điều đó hết. Expanded (máy tính bảng Android): cuối vùng nội dung, rộng theo cột nội dung `[ASSUMPTION]`. |
| ④ Video sau khi lưu | Chỉ sau khi lưu một Giao dịch **mới** từ S11 mở trong app ([+], Ghi nhanh, hàng Mẫu, tiêu đề ngày, "+ Ghi giao dịch", nút "Trả" ở S27). Trình tự: form đóng → snackbar "Đã lưu" trên màn trước (0,8 giây) → đôi khi video toàn màn; bỏ qua được sau 5 giây, luôn có nút đóng; đóng xong ở lại đúng màn đó, snackbar không lặp lại. Tần suất: tối đa 1 lần mỗi 4 lần lưu, cách lần trước ít nhất 10 phút, tối đa 4 lần mỗi ngày (giờ Việt Nam). Chỉ khi video đã tải sẵn; chưa có thì bỏ qua lần này, không chờ. |
| ④ Không bao giờ hiện video | 3 ngày đầu sau khi Hộ được tạo; "Lưu & tiếp" (nếu S11 có nút này, UX-Q33); ghi từ widget, thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app (HV-23); nhập file; sửa, xoá, sao chép rồi sửa, sửa hàng loạt; xác nhận đề xuất từ AI; đang offline (lần lưu đó không tính); app đang ở nền. Lần lưu không hợp lệ không tính vào 4 lần. |
| ✕ trên thẻ native | Nhãn đọc "Ẩn quảng cáo". Ẩn mọi thẻ native (Home và Sổ) trên máy này 24 giờ; không đồng bộ giữa các máy `[ASSUMPTION: ẩn cả Sổ]`. Tiêu điểm sang phần kế tiếp. |
| "Bỏ quảng cáo" | Link chữ nhỏ dưới mỗi thẻ native, mở màn Gói (FR-33, `/plan`); màn Gói chưa có thì link không hiện `[ASSUMPTION]`. Banner không có link (SDK vẽ cả khung) `[ASSUMPTION]`. |
| Video có thưởng (FR-40) | Trong Trợ lý AI khi còn ≤ 1 Lượt AI hay đã hết: `{components.ad-rewarded-offer}` "Xem video, nhận +5 Lượt AI" + "Còn N lần hôm nay" (tối đa 3). Cần mạng. Xem hết → "Đang xác nhận…" → khi máy chủ xác nhận: "+5 Lượt AI cho Hộ hôm nay" và số lượt còn lại tăng. Đóng sớm, lỗi hay không xác nhận được trong 60 giây: "Chưa nhận được thưởng. Thử lại sau." `[ASSUMPTION: 60 giây]`; không trừ lần nào khi không có thưởng. |
| Mất mạng, chặn quảng cáo | Vị trí biến mất, không chỗ trống, không thông báo lỗi. Không thử tải lại liên tục: thử lại khi màn dựng lại hoặc có mạng lại `[ASSUMPTION]`. |
| Đồng ý, riêng tư | Quảng cáo chỉ tải sau S2; luôn không cá nhân hoá (CR-4, PRD Q-ADS-1). Không bao giờ gửi số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ, Hộ hay Thành viên cho mạng quảng cáo. Thống kê (sau đồng ý) chỉ mang vị trí và lý do. Chính sách bảo mật (CR-2) có mục quảng cáo `[ASSUMPTION]`. |
| Trình đọc màn hình | Thẻ native đọc "Quảng cáo. <tiêu đề>. <dòng phụ>", rồi nút hành động, "Ẩn quảng cáo", "Bỏ quảng cáo"; không phải live region. Banner đọc "Quảng cáo" rồi nội dung của SDK. Video: SDK quản lý tiêu điểm; đóng xong tiêu điểm về chỗ như sau Lưu. Vùng chạm ✕ và link ≥ 48. Cỡ chữ 200%: thẻ cao lên, không cắt; banner giữ chiều cao của SDK. |
| Vai trò | Mọi Vai trò ở Hộ Miễn phí thấy thẻ native và banner (kể cả Người xem, Người ghi tạm khoá), trừ Thành viên trẻ em. Video sau khi lưu chỉ tới người ghi. |

## Gói, mã ưu đãi và trang quản trị (P3)

FR-33, FR-69, FR-70, FR-71, AD-33, AD-34, Epic 18; Vuong chốt 11/12/2026: Premium miễn phí cho gia đình, quà tặng trong khuyến mãi, cấp và thu hồi từ trang quản trị; trang quản trị có số người dùng, thời lượng và tần suất dùng; thu hồi khi gian lận. Màn và câu chữ dưới đây là `[ASSUMPTION]`. Số S48–S54 để dành cho PR #73. Phần riêng của OurMoney, không theo Money Manager.

| Phần | Hành vi |
|---|---|
| S23 Cài đặt Hộ › Gói | Mọi Thành viên: một `{components.settings-row}` chỉ đọc "Gói" với giá trị "Premium · Quà tặng · đến 11/03/2027" (hoặc "trọn đời", "Mua", "Mã ưu đãi", "Miễn phí"). Không tên người tặng; người mua hay người nhận hiện tên Thành viên (FR-33). |
| S55 Gói của bạn | Cài đặt › Gói (mọi Vai trò, app Android và web; iOS không có ô nhập mã). Phần 1: Gói của Hộ đang mở (như S23). Phần 2 "Quà tặng và mã của bạn": mỗi nguồn một hàng "Premium · Quà tặng · đến …" + "Đang áp cho Hộ <tên>" hoặc "Chưa áp" + nút "Áp cho Hộ" (sheet chọn Hộ mình là Chủ hộ hoặc Người ghi; Hộ đang có Gói cao hơn thì ghi rõ). Phần 3: hàng "Nhập mã ưu đãi" mở sheet: ô mã (tự viết hoa, bỏ khoảng trắng và gạch), nút "Đổi mã". Cần mạng. |
| Đổi mã: kết quả | Thành công: "Đã nhận Premium 3 tháng cho Hộ <tên>" (hoặc "Chọn Hộ để áp" khi có nhiều Hộ) và S23 đổi trong vòng 1 phút. Lỗi, mỗi loại một câu, không nói gì về mã khác: "Mã không đúng", "Mã đã hết hạn", "Mã đã dùng hết lượt", "Bạn đã dùng một mã của đợt này", "Tài khoản này không đổi được mã", "Bạn thử quá nhiều lần. Thử lại sau 1 giờ". Offline: nút tắt, "Cần mạng". |
| Gói hết hạn, bị thu hồi | Như FR-34 (Người ghi tạm khoá, quảng cáo quay lại). Thu hồi vì gian lận: người nhận thấy hàng nguồn "Đã thu hồi" và câu "Liên hệ hỗ trợ nếu bạn nghĩ đây là nhầm lẫn" `[ASSUMPTION]`; không nêu chi tiết dấu hiệu. |
| Lối vào trang quản trị | Chỉ bản web, chỉ tài khoản có quyền quản trị: mục "Quản trị" cuối sidebar (expanded) và hàng "Quản trị" cuối S34 (compact). Người khác không thấy gì; gõ `/admin` → Trang chủ. Trang quản trị ngoài shell của Hộ: không household-switcher, không bottom-nav, một thanh trên "Quản trị OurMoney" có chip môi trường (`dev` / `prod`) và nút "Về app"; điều hướng trong trang: Tổng quan · Người dùng · Mã ưu đãi · Dấu hiệu gian lận (tab trên compact, sidebar riêng trên expanded). |
| S56 Tổng quan | Hàng `{components.admin-stat-tile}`: Người dùng, Hộ, Người dùng mới hôm qua; DAU · WAU · MAU · DAU/MAU; biểu đồ cột người dùng mới 30 ngày (`chart-frame`); nhóm số ngày dùng trong 30 ngày (1, 2–7, 8–20, 21+, thanh ngang có số); tỷ lệ nền tảng; Premium theo nguồn (Mua · Quà tặng · Mã ưu đãi). Dòng "Số liệu đến hết ngày <hôm qua>, cập nhật lúc 01:00". Thẻ "Thời lượng sử dụng" chỉ có câu "Xem trên Google Analytics (chỉ gồm người đã đồng ý Analytics)" + link mở tab mới. Chưa có số liệu: `empty-state` "Chưa có số liệu. Job chạy lúc 01:00 mỗi đêm." |
| S57 Người dùng | Ô tìm theo email (khớp đầy đủ hoặc tiền tố, tối thiểu 3 ký tự), danh sách: email, ngày tạo, dùng gần nhất, Gói. Không liệt kê toàn bộ người dùng `[ASSUMPTION]`. |
| S58 Chi tiết người dùng | Email, ngày tạo, dùng gần nhất, số ngày dùng/30, nền tảng, trạng thái (đang hoạt động / đã khoá / bị chặn đổi mã), các Hộ (mã Hộ rút gọn, Vai trò, số Thành viên; **không** tên Hộ, không số liệu sổ), nguồn Gói (nguồn, tier, hạn, Hộ đang áp, lý do), dấu hiệu gian lận đang mở. Hành động, mỗi cái mở `confirm-dialog` có ô **lý do bắt buộc**: "Tặng Premium" (1 · 3 · 12 tháng · trọn đời), "Thu hồi" (chỉ trên hàng Quà tặng, Mã ưu đãi), "Khoá tài khoản" / "Mở khoá", "Chặn đổi mã" / "Bỏ chặn". Hàng nguồn Mua: không có Thu hồi, có link "Mở Google Play Console" và "Mở RevenueCat". Thao tác thay đổi đòi đăng nhập lại khi phiên đăng nhập cũ hơn 15 phút. Xong: snackbar + dòng mới trong "Nhật ký quản trị" ở cuối màn. |
| S59 Mã ưu đãi | Danh sách lô: tiền tố, số mã, đã đổi, thời hạn Premium, hạn đổi, trạng thái. "Tạo lô": tiền tố (2–8 chữ), số mã (1–10.000), thời hạn (1 · 3 · 12 tháng), hạn đổi (ngày), số lần dùng mỗi mã (mặc định 1), lý do. Tạo xong: mã hiện **một lần** với nút "Tải CSV" và cảnh báo "Mã chỉ hiện một lần"; đóng là không xem lại được. Chi tiết lô: lần đổi (email, thời điểm), "Tắt lô", tìm và tắt một mã (dán mã). |
| S60 Dấu hiệu gian lận | Danh sách đang mở: loại (câu thường: "3 tài khoản đổi mã từ cùng một thiết bị"), người dùng, thời điểm, số đếm. Chạm → S58 của người đó. "Bỏ qua" hoặc "Đã xử lý" kèm ghi chú. Không gì tự thu hồi. |
| Riêng tư của trang quản trị | Không màn nào hiện số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ hay tên Hộ. Mọi thao tác thay đổi ghi nhật ký (người làm, đối tượng, lý do); nhật ký chỉ xem, không xoá. |
| Trình đọc màn hình, cỡ chữ | Như phần còn lại của app: ô số liệu đọc "Người dùng hoạt động 30 ngày, 1.204"; biểu đồ có dạng bảng (`chart-frame`); 200% không cắt. |

## Đăng nhập và tài khoản

S1, S6, S8 (FR-1, FR-2, FR-31). Phần riêng của OurMoney, không theo Money Manager.

| Bước | Hành vi |
|---|---|
| S1 lựa chọn | "Tiếp tục với Google" · "Đăng nhập bằng email" · "Tạo tài khoản bằng email". |
| Đăng nhập email | Email + mật khẩu (nút hiện/ẩn) + "Quên mật khẩu?". Ô cho phép tự điền và dán (trình quản lý mật khẩu). Sai: "Email hoặc mật khẩu không đúng" (không nói phần nào sai). Thử quá nhiều lần: "Thử lại sau ít phút" `[ASSUMPTION]`. |
| Tạo tài khoản email | Email + mật khẩu (yêu cầu mật khẩu hiện trước khi gõ `[ASSUMPTION: tối thiểu 8 ký tự]`). Email đã có tài khoản: "Email này đã có tài khoản" + "Đăng nhập" / "Quên mật khẩu". Xác minh email: `[ASSUMPTION]` gửi email xác minh nhưng không chặn dùng app — UX-Q22. |
| Quên mật khẩu | Nhập email → "Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại" (không lộ email có tồn tại) → link mở trang đặt lại → quay về S1. |
| Sau đăng nhập | Lần đầu → S2. Đến từ link mời → tiếp S4. Đến từ S8 → luồng xoá tài khoản. Đã có Hộ → Home của Hộ gần nhất. Chưa có Hộ → S3 (kèm "Tôi có mã mời"). |
| Cài PIN (S34 › Bảo mật) | Bật khoá → nhập PIN → nhập lại → chọn thời gian hỏi lại → bật sinh trắc nếu thiết bị có (Android: vân tay; web: WebAuthn khi trình duyệt hỗ trợ). Độ dài PIN `[ASSUMPTION: 4–6 chữ số]`. |
| S6 mở khoá | `{components.pin-pad}`; sinh trắc tự hỏi khi bật; "Quên PIN?" → đăng nhập lại (FR-2). |
| S8 trang xoá công khai | Đăng nhập (Google hoặc email) → cùng luồng hai bước như S37. Lỗi: sai đăng nhập (như trên), mất mạng ("Cần mạng" + Thử lại), tài khoản đã xoá ("Tài khoản này đã được xoá"), đang chờ xoá ("Yêu cầu xoá đã ghi nhận ngày …, hoàn tất trong thời hạn ở chính sách bảo mật"). Một trang, không dùng khung điều hướng của app. |

## Hành vi theo Money Manager

Các luồng P1 không có hành trình riêng được đặc tả bằng bảng hành vi (quyết định ghi đè trong memlog). Quy tắc sản phẩm ở FR; bảng chỉ ghi điểm vào, phản hồi giao diện, xác nhận, trạng thái. Chi tiết PRD chưa viết thì theo quy tắc ưu tiên ở Foundation (PRD §0 — MM 4.13.3 chỉ lấp chỗ trống của tính năng chung). Chỗ PRD ghi "kiểm tra trên máy đang dùng MM" giữ nguyên rủi ro của PRD §11.

**HV-1 Trả góp** (FR-53, FR-9, FR-30; vị trí M)

| Bước | Hành vi |
|---|---|
| Ghi | S11 tab Chi, Tài khoản tiền là thẻ tín dụng → trường thu gọn "Trả góp"; mở ra nhập n tháng; hiện trước số tiền mỗi phần (cách chia theo FR-53). Tài khoản tiền khác thẻ: trường không có. |
| Sau khi lưu | Một Giao dịch Chi đủ số tiền vào ngày mua; S12 có khối Trả góp: đã trả x/n, còn lại, tổng. S27 có danh sách "Trả góp đang chạy". |
| **Gắn Trả góp cho khoản Chi đã có** (Chi nhập từ MM, hoặc quên chọn khi ghi) | Điểm vào: S12 của một khoản Chi trên thẻ tín dụng → "Trả góp" (Chủ hộ, Người ghi); hoặc mục "Trả góp đang chạy" trong danh sách khai lại (HV-20) → S27 › nút "Gắn Trả góp" cạnh tiêu đề "Trả góp đang chạy" → chọn khoản Chi của thẻ. Nhập n; app tính sẵn "đã trả x/n" từ ngày mua và các Chu kỳ sao kê đã chốt (FR-53), hiện kèm giải thích. Sửa x bằng tay: `[ASSUMPTION]` không cho — FR-30 nói "nhập số phần đã trả", FR-53 nói x tính từ chu kỳ đã chốt: UX-Q20. |
| Sửa / dừng | Cùng một hành động ở S27 và S12: sửa n hoặc "Tất toán sớm"; hộp thoại nói phần chưa đến hạn xử lý thế nào (FR-53). |
| Sao chép | Không chép liên kết Trả góp (FR-51). |
| Đổi Tài khoản tiền khỏi thẻ | UX-Q9. |

**HV-2 Nhập Excel theo mẫu, xuất Excel/CSV/JSON** (FR-57, FR-30, FR-31, CR-3; vị trí F)

| Bước | Hành vi |
|---|---|
| Vào nhập | Cài đặt › Nhập (Chủ hộ) → chọn nguồn, ba hàng radio có dòng mô tả: **"Money Manager — file sao lưu (.mmbak)"** ("Đủ nhất: tài khoản, nhóm, thẻ, danh mục, chuyển khoản, phí, tag"; đặt đầu danh sách, nhãn "Khuyên dùng") · "Money Manager — file xuất Excel" (UJ-1) · "Excel theo mẫu". Chọn nguồn rồi mới mở bộ chọn file; bộ chọn lọc theo đuôi của nguồn (`.mmbak`, `.xlsx`) nhưng vẫn kiểm nội dung file (Story 9.5) `[ASSUMPTION: câu chữ, thứ tự]`. Người không phải Chủ hộ không thấy mục Nhập `[ASSUMPTION]`. |
| Tải mẫu | "Tải file mẫu" → `.xlsx`, tên cột theo Ngôn ngữ giao diện (FR-57). |
| Xem trước, nhập | Như UJ-1 bước 5–6; báo dòng trùng sẽ bỏ qua; tiến độ và lỗi: §State › Nhập file. Cần mạng; offline: nút tắt kèm lý do. |
| Xem trước file sao lưu (.mmbak) | Cùng màn xem trước của Story 9.2, thêm các phần gập/mở theo thứ tự: **Tóm tắt** (số Giao dịch theo loại, khoảng ngày, số dòng trùng sẽ bỏ qua, số dòng lỗi) · **Tiền tệ** (tiền tệ phụ và tỷ giá hiện hành; tiền tệ tự tạo không có mã ISO, ví dụ đơn vị vàng: chọn "Để lại, nhập sau khi có Tài khoản vàng" (mặc định) hoặc "Nhập theo giá trị VND" kèm câu giải thích) · **Nhóm và Tài khoản tiền** (theo nhóm và thứ tự của Money Manager; mỗi hàng: tên, loại đề xuất, tiền tệ, Số dư tính được, chip "Ẩn", "Thẻ · trả từ …", "Chuyển khoản tính như Chi"; chạm mở form khai như Story 9.2 với giá trị điền sẵn từ file; vẫn có ô "Số dư ở Money Manager" để đối chiếu, khác thì hàng có chip "Lệch") · **Danh mục** (cây Thu/Chi, gộp vào Danh mục có sẵn hoặc tạo mới; nhóm "Chưa dùng" bật/tắt nhập cả nhóm; Danh mục đã xoá ở Money Manager mà còn Giao dịch có nhãn "Sẽ ẩn") · **Tag** · **Cài đặt đề xuất** (mỗi cài đặt một công tắc, mặc định tắt, hiện giá trị hiện tại → giá trị Money Manager) · **Cần kiểm tra** (Giao dịch điều chỉnh loại lạ, Chuyển khoản thiếu một phía). Không có số tiền, tên nào ra log hay Analytics `[ASSUMPTION: thứ tự, câu chữ]`. |
| Xuất | S19 (`{components.bottom-sheet}` "Xuất"): Định dạng Excel (.xlsx) / CSV (JSON chỉ ở Cài đặt); Khoảng: Kỳ đang xem (mặc định, ghi khoảng) / Toàn bộ dữ liệu / Tuỳ chọn; một nút chính nói việc "Xuất CSV · 05/11 – 04/12/2026" → lưu về máy / bảng chia sẻ. Mọi Vai trò (FR-31), theo quyền xem (FR-13). Xuất từ Sổ đang lọc: UX-Q8. |

**HV-3 Chuyển khoản tính như Chi** (FR-50, FR-10)

| Bước | Hành vi |
|---|---|
| Bật | S25 của Tài khoản tiền loại tiết kiệm, bảo hiểm, đầu tư, khoản vay: công tắc "Chuyển khoản tính như Chi" (mặc định tắt; Chủ hộ). Bật/tắt → hộp thoại: áp cho cả Chuyển khoản cũ, báo cáo sẽ tính lại. |
| Trong sổ | Vẫn là dòng Chuyển khoản (không Danh mục, trung tính) + tag "Tính như Chi"; số tiền tính vào tổng Chi của khoảng đang xem. |
| Báo cáo | Tab Danh mục: dòng riêng mang tên Tài khoản tiền đích. Tab Tài khoản tiền/Quỹ: thuộc Tài khoản tiền nguồn. Ngân sách theo FR-26. |

**HV-4 Đa tiền tệ** (FR-11; vị trí A)

| Bước | Hành vi |
|---|---|
| Cài đặt | S23 › Tiền tệ và vàng: thêm tiền tệ, Loại vàng (S54), tỷ giá và giá quy đổi hiện hành, "Cập nhật giá" (S53, Chủ hộ) với giá thị trường gợi ý (FR-68, §Vàng). Tiền chính chỉ đọc khi Hộ đã có Giao dịch. |
| Thu/Chi | Số tiền theo tiền tệ của Tài khoản tiền; trường "Tỷ giá" thu gọn điền sẵn tỷ giá hiện hành hiệu lực, sửa được cho riêng Giao dịch, có chip "Dùng giá thị trường" khi giá thị trường khác (FR-68); dòng phụ "≈ X ₫" theo Tiền chính `[ASSUMPTION]`. Tài khoản vàng: xem §Vàng. |
| Chuyển khoản khác tiền tệ | Ba ô: số tiền nguồn, tỷ giá, số tiền đích; ô nào tính lại ô nào theo FR-11 — ô vừa được tính lại nháy nhãn "đã tính lại" (không chỉ màu). Phí theo tiền tệ nguồn. |
| Hiển thị | Dòng hiện số tiền theo tiền tệ gốc; mọi tổng bằng Tiền chính. |

**HV-5 Số tiền âm / hoàn tiền** (FR-14; quyết định 25/11/2026): gõ `−` ở đầu ô số tiền trong tab Chi hoặc Thu, chọn cùng Danh mục với khoản gốc; dòng kết quả "= −25.000 ₫". **Hiển thị Chi âm:** `+25.000 ₫` màu `{colors.income-text}` với tag "Hoàn", vẫn nằm dưới Danh mục Chi của nó; trừ thẳng vào tổng Chi, báo cáo, Ngân sách (FR-14). Trình đọc màn hình: "Hoàn tiền, <Danh mục>, 25.000 đồng" — không bao giờ đọc "Thu". **Thu âm:** `−X ₫` `{colors.expense-text}` + tag "Giảm thu" `[ASSUMPTION — UX-Q24]`.

**HV-6 Sao chép** (FR-51): S12 › nút "Sao chép" trên thanh trên (Story 4.17, 11.1) → "Giữ ngày gốc" / "Lấy hôm nay" → S11 mở với mọi trường đã chép (trừ những gì FR-51 loại), **chưa lưu** tới khi bấm Lưu. Người xem không có hành động này.

**HV-7 Sửa hàng loạt** (FR-52)

| Bước | Hành vi |
|---|---|
| Chọn | §Interaction › Chọn nhiều. Thanh hành động hiện số đã chọn. |
| Chọn trường | Một trường mỗi lần: ngày, ghi chú, Tài khoản tiền, Danh mục, Tag; hoặc Xoá. Bộ chọn chỉ có giá trị hợp lệ (Danh mục theo loại; Tài khoản tiền người sửa được xem). |
| Xác nhận | "Đổi N Giao dịch, bỏ qua M (lý do)" (FR-52). Xoá: "Chuyển N Giao dịch vào Thùng rác (khôi phục trong 30 ngày)". |
| Sau | Mỗi Giao dịch có một mục Lịch sử sửa; thoát chế độ chọn; snackbar + thông báo "Đã đổi N Giao dịch"; offline thì các dòng có pill. |

**HV-8 Cách xem Ngày / Lịch / Tuần / Tháng / Tổng kết / Notes; xu hướng** (FR-25, FR-24, FR-55; vị trí E, I)

| Cách xem | Hành vi |
|---|---|
| Ngày | Nhóm theo ngày, Thu/Chi mỗi ngày, Ghi chú theo ngày đầu nhóm, dòng Carry-over đầu Kỳ khi bật. |
| Lịch | Lịch tháng của Kỳ, `{components.calendar-cell}`: Thu, Chi từng ngày (Còn lại của ngày ở cách xem Ngày và trong nhãn đọc), biểu tượng ghi chú khi ngày có Ghi chú theo ngày; Còn lại của Kỳ (gồm Carry-over khi bật) ở `summary-strip` trong đầu ghim (Story 4.14). Chạm ngày → Ngày. Cỡ chữ lớn: §Accessibility Floor. |
| Tuần | Mỗi tuần trong Kỳ một `{components.period-row}` Thu/Chi/Còn lại; tuần đầu/cuối có thể ngắn hơn (FR-25). Không có Carry-over. |
| Tháng | Mỗi Kỳ trong năm một dòng; bộ chọn khoảng đổi theo năm `[ASSUMPTION]`. Không có Carry-over. |
| Tổng kết | Thu, Chi, Còn lại của Kỳ (gồm Carry-over khi bật) trong `summary-strip` của đầu ghim; chi theo Tài khoản tiền; tình hình Ngân sách rút gọn (`{components.budget-bar}`). |
| Notes | Mọi Ghi chú theo ngày, mới nhất trước `[ASSUMPTION]`; chạm → S15. |
| Xu hướng | Báo cáo › tab **Xu hướng** (UX-Q4 đã đóng): mỗi Kỳ một nhóm cột Thu/Chi (`{colors.income}` / `{colors.expense}`) + đường Còn lại (`{colors.chart-line}`), dòng tóm tắt ("Chi cao nhất: 05/08 – 04/09, 27.900.000 ₫") + "Xem dạng bảng". Cửa sổ: 6 Kỳ kết thúc ở Kỳ đang chọn, period-selector lùi/tiến một Kỳ `[ASSUMPTION]`. Xu hướng của một Danh mục: từ "Xem xu hướng" trong hàng Danh mục đã mở ở tab Báo cáo → tab Xu hướng lọc theo Danh mục đó (màu của Danh mục trong `{colors.chart-1}`..`{colors.chart-8}`), có chip ✕ để bỏ lọc. |
| Màn mở đầu | Cài đặt › Hiển thị: Ngày hoặc Lịch, theo Người dùng. |

**HV-9 Carry-over** (FR-54; vị trí A): S23 công tắc "Chuyển số dư sang Kỳ sau" (Chủ hộ, mặc định tắt). Bật/tắt → hộp thoại nói các cách xem sổ sẽ tính lại. Khi bật, phần chuyển sang **chỉ** vào Sổ › Ngày (dòng `{components.carry-over-row}` đầu Kỳ), Lịch và Tổng kết (dòng + Còn lại của Kỳ gồm phần chuyển sang). **Không** vào: Báo cáo, Ngân sách (FR-54), Sổ › Tuần/Tháng, "Tổng của kết quả" khi lọc, thẻ theo Tài khoản tiền ở S14, màn Tài khoản tiền (luôn Số dư luỹ kế). Period card ở Home và widget tổng **không** gồm Carry-over `[ASSUMPTION — UX-Q18]` (không phải cách xem sổ của FR-25).

**HV-10 Ghi chú theo ngày** (FR-55): Chủ hộ, Người ghi. Tạo từ ô ngày (Lịch, qua menu của ô) hoặc nút "Tạo" ở Notes `[Vuong xác nhận 08/12: điểm vào]`; sửa bằng cách chạm `{components.day-note-card}`. Tiêu đề ngày (Ngày) không mở S15: từ Story 4.12 chạm tiêu đề ngày là ghi Giao dịch ngày đó (theo Money Manager) `[Vuong xác nhận 08/12: bỏ lối tạo ghi chú từ tiêu đề ngày]`. S15: ngày, nội dung, màu (tuỳ chọn, trang trí — `{components.day-note-card}`; tạm chọn từ sáu màu `accentPalette` hiện thành hàng ô tròn, mỗi ô có nhãn đọc tên màu, kèm "Không màu" `[Vuong xác nhận 08/12]`). Một ngày nhiều ghi chú. Ghi offline được, có pill như Giao dịch `[Vuong xác nhận 08/12: pill]`. Cả Hộ thấy. Tìm kiếm của Sổ tìm cả ghi chú này.

**HV-11 Ngân sách** (FR-26; vị trí D; [mockup](mockups/key-budget-mobile.html))

| Bước | Hành vi |
|---|---|
| Xem | Báo cáo › tab **Ngân sách**, theo period-selector; Chủ hộ có nút chữ "Sửa" (`button-text`, đọc "Sửa Ngân sách") ở cuối hàng period-selector (Story 4.16), không còn nút lớn đầu màn. Thứ tự: dòng tóm tắt bằng chữ ("1 Danh mục vượt Ngân sách: Ăn uống, vượt 600.000 ₫") · hàng **tổng Ngân sách** (tổng đã chi / tổng hạn mức) · mỗi Danh mục có Ngân sách một hàng `{components.budget-bar}` ("đã chi / hạn mức" + "Còn X" hoặc "Vượt X") · dưới cùng các Danh mục chưa có Ngân sách, ghi "Chưa đặt", không có thanh · chú thích "Không gồm Tài khoản riêng của người khác" · "Xem dạng bảng". Mọi Thành viên xem, theo quyền xem. |
| Thực chi | Như tổng Chi của Danh mục ở tab Báo cáo cùng khoảng. Mục "Loại Giao dịch điều chỉnh khỏi Thu/Chi" (HV-18) trong menu ⋮ của Báo cáo (Story 4.16) **cũng áp** cho thực chi ở tab Ngân sách; khi bật, tab Ngân sách ghi thêm chú thích "Đã loại Giao dịch điều chỉnh". |
| Đặt / sửa | Chủ hộ: "Sửa" cạnh period-selector (ẩn với người khác) → chọn Danh mục → màn con toàn phần (quay lại + tiêu đề "Ngân sách <Danh mục>", không bottom-nav): Danh mục, Kỳ, `{components.amount-input}` + bàn phím số (dòng kết quả trung tính), dòng "Sao từ Kỳ trước: X", nút "Lưu · X". Cách chọn Danh mục sau "Sửa Ngân sách": danh sách Danh mục, chạm một hàng `[ASSUMPTION]`. |
| Kỳ mới | Tự sao từ Kỳ trước; hiện "Sao từ Kỳ trước", sửa được. |
| Khác | Sổ › Tổng kết hiện bản rút gọn. Không có cảnh báo vượt (FR-29 là P2). |

**HV-12 Ảnh** (FR-19): S11 chip "Ảnh" → chụp hoặc chọn nhiều; hàng `{components.photo-thumb}`, xoá từng ảnh trước khi lưu. S12: chạm ảnh → xem toàn màn có nút Trước / Sau, nhãn "Ảnh 2 trên 5" (vuốt cũng được), "Lưu về máy", "Đóng". Offline và lỗi tải: §State. Mọi Thành viên xem được.

**HV-13 Nhắc ghi sổ hằng ngày** (FR-56)

| Nền tảng | Hành vi |
|---|---|
| Chung | Cài đặt › Nhắc ghi sổ: công tắc (mặc định tắt) + giờ; theo Người dùng và thiết bị; chỉ Chủ hộ, Người ghi. Chạm thông báo → S11 (qua S6 nếu khoá bật). Nội dung không có số tiền, tên Tài khoản tiền/Quỹ. |
| Android | Thông báo cục bộ, chạy cả khi mất mạng. Xin quyền thông báo khi bật (luồng ở HV-23 › Quyền). Một nút hành động "Ghi ngay" → S11 tab Chi (qua S6 nếu khoá bật); chạm thân như mục Chung. |
| Web | Bật → xin quyền thông báo của trình duyệt; chú thích "Có thể trễ hoặc không tới; cần mạng lúc đến giờ". iPhone chưa thêm vào màn hình chính: công tắc tắt, lý do đọc được (iOS 16.4+). |

**HV-14 Widget Android** (FR-22; vị trí I). PRD FR-22 định nghĩa hai widget; dùng đúng tên đó. Kiểu thứ ba của Money Manager: UX-Q10.

| | Widget ghi nhanh (S38) | Widget tổng (S39) |
|---|---|---|
| Nội dung | Nút Chi, Thu, Chuyển khoản nội bộ; tuỳ chọn hàng Mẫu giao dịch (tối đa 4 `[ASSUMPTION]`) | Thu, Chi, Còn lại của Kỳ hiện tại, theo quy tắc tổng của FR-25 (gồm ngoại lệ FR-50) và quyền xem (FR-13); dòng Kỳ; không gồm Carry-over `[ASSUMPTION — UX-Q18]` |
| Kích thước | 4×1 (chỉ nút), 4×2 (có Mẫu) `[ASSUMPTION]` | 2×1, 4×1 `[ASSUMPTION]` |
| Chạm | Nút → S11 đúng tab. Mẫu → S11 đã điền sẵn, Lưu bật nếu Mẫu có số tiền `[ASSUMPTION: không lưu thẳng từ widget — UX-Q10]` | Chạm → Home |
| Khoá app bật | Nút ghi mở form sau khi mở khoá | Không hiện số: "Mở khoá để xem" |
| Người xem, Người ghi tạm khoá | Không có nút ghi (widget chỉ còn tên app + "Chỉ xem") | Như mọi người |
| Nút | Theo `{components.quick-record-button}`: Chi là nút chính, Thu và Chuyển khoản là nút phụ có viền; màu theo chủ đề màu đang chọn mà app ghi vào kho widget, không màu Thu/Chi `[Vuong xác nhận 08/12]`. | — |
| Chung | Độ trong suốt ở Cài đặt › Hiển thị; nhãn đọc cho từng nút ("Ghi Chi"); không hiện Tài khoản riêng của người khác; không có trên bản web (mục độ trong suốt ẩn trên web) | |

**HV-15 Loại Tài khoản tiền, nhóm, Tính vào tổng, ẩn, xoá, chi tiết** (FR-7, FR-9, FR-10; vị trí C, G)

| Bước | Hành vi |
|---|---|
| S24 | Gốc của tab **Tài khoản** từ Story 4.19 (trước đó: màn con của tab Hộ), đoạn "Tài khoản chung" của `segmented-tabs` Tài khoản chung · Tài khoản riêng, chỉ gồm tài khoản cả Hộ thấy; [mockup](mockups/key-money-accounts-mobile.html) còn bố cục cũ. Thanh trên (Story 4.18): "+" Tạo Tài khoản tiền và ⋮ (Tạo nhóm, Sắp xếp), chỉ Chủ hộ; không còn ba nút lớn. `{components.net-worth-chart}` ở đầu, thu thành một hàng tóm tắt; `{components.account-group-header}` thu gọn/mở theo Người dùng; mỗi Tài khoản tiền: tên, dòng loại, Số dư (âm: `−` + chữ Chi, kể cả tổng nhóm âm); tắt "Tính vào tổng" → tag "Không tính vào tổng", không cộng vào tổng; bật Chuyển khoản tính như Chi → tag "Tính như Chi". Thẻ ghi nợ: không có Số dư riêng, dòng phụ "Trừ vào <tài khoản liên kết>" `[ASSUMPTION]`. Chủ hộ: "Sắp xếp" (§Interaction › Sắp xếp), tạo/đổi tên nhóm. Cuối màn: nhóm "Đã ẩn (N)" (mặc định thu gọn) rồi lối vào "Tài khoản tiền đã xoá" (S28). |
| S25 | "Ai xem được" ở đầu (Cả Hộ / Chỉ mình tôi; Chủ hộ chọn khi tạo, Người ghi luôn là Chỉ mình tôi, sửa thì chỉ đọc), rồi chọn loại, form đổi theo loại: thẻ tín dụng (Tài khoản thanh toán, ngày chốt sao kê, ngày thanh toán); thẻ ghi nợ (tài khoản liên kết); tiết kiệm/bảo hiểm/đầu tư/khoản vay (Chuyển khoản tính như Chi); Quỹ (HV-19). Tài khoản riêng không có loại thẻ và Vàng. Các trường: tên, tiền tệ, số dư ban đầu, nhóm, Tính vào tổng, Ẩn. |
| Xoá | Hộp thoại: số Giao dịch bị ảnh hưởng + danh sách Tài khoản tiền có Chuyển khoản với nó (FR-7). Sau xoá: ở S28, khôi phục được. |
| S26 | Thanh trên (Story 4.18): Sửa (S25) và ⋮ "Điều chỉnh số dư", chỉ Chủ hộ; nội dung: Số dư → bộ chuyển Ngày / Tháng / Năm → period-selector → `summary-strip` Tiền vào · Tiền ra · Số dư cuối → khối ngày (Story 4.13). Bộ chuyển Ngày / Tháng / Năm: Giao dịch, tổng vào, tổng ra, Số dư cuối mỗi khoảng. Thẻ tín dụng: S27. Quỹ cũng xem ở S26 (Quỹ là Tài khoản tiền, FR-13; không có màn chi tiết Tài khoản riêng). Ngày: mỗi ngày một `{components.day-group-header}` biến thể Tài khoản tiền; [+] (compact/medium), "+ Ghi giao dịch" (expanded) và chạm tiêu đề ngày mở S11 đã điền Tài khoản tiền này (tiêu đề ngày: thêm ngày đó) — §S11 › Điền sẵn theo ngữ cảnh (Story 4.12, theo Money Manager). |
| S27 | Màn con (quay lại + tên thẻ; bottom-nav giữ tab cha; [mockup](mockups/key-credit-card-mobile.html)). Thứ tự: **Dư nợ** (mọi khoản Chi chưa trả của thẻ, gồm phần Trả góp chưa đến hạn, có dòng giải thích) → **Số phải trả** của Chu kỳ sao kê đã chốt (dòng giải thích: chu kỳ, phần Chi + phần Trả góp đến hạn, hạn trả) → nút chính "Trả <Số phải trả> từ <Tài khoản thanh toán>" + dòng "Mở Chuyển khoản … Sửa được số tiền trước khi lưu." → khối **Thẻ** chỉ đọc (Tài khoản thanh toán, ngày chốt sao kê, ngày thanh toán; sửa ở S25) → **Trả góp đang chạy** (nút "Gắn Trả góp"; mỗi khoản: tên, Danh mục · ngày mua · n phần × số tiền, "đã trả x/n · Còn lại X trên Y", nút "Sửa" và "Tất toán sớm") → **Giao dịch gần đây** của thẻ. Dư nợ và Số phải trả là số tiền nợ, không dấu, chữ trung tính (DESIGN summary-card `figureNeutralColor`); Số dư của thẻ ở S24 vẫn là số âm. |
| Quyền | Người ghi, Người xem: xem S24/S26, không có nút tạo/sửa (trừ Tài khoản riêng của mình). |

**HV-16 Tự hoàn thành ghi chú** (FR-16): gõ ≥ 1 ký tự `[ASSUMPTION]` trong ô Ghi chú → tối đa 5 gợi ý trong `{components.note-suggestion}` từ ghi chú đã dùng (không gồm Tài khoản riêng của người khác); chạm hoặc Enter → điền; số gợi ý được đọc ("3 gợi ý"). Cài đặt › "Xoá gợi ý ghi chú" → hộp thoại → chỉ áp cho người đó.

**HV-17 Chuyển khoản vào Tài khoản riêng của người khác** (FR-13): S11 tab Chuyển khoản, bộ chọn **Đích** có nhóm "Tài khoản riêng của Thành viên khác", mỗi Thành viên có Tài khoản riêng một hàng "Tài khoản riêng của Lan". Không có ở Nguồn. Tiền vào Tài khoản nhận tiền mặc định của Lan (§Quyền riêng tư). Sau lưu: dòng "Techcombank → Tài khoản riêng của Lan". Quyền sửa/xoá: §Quyền riêng tư › S12 hành động. ⇄ tắt. Lan thấy dòng với tên Quỹ thật của mình.

**HV-18 Điều chỉnh số dư** (FR-8, FR-10)

| Bước | Hành vi |
|---|---|
| Vào | S26 › "Điều chỉnh số dư" (chỉ Chủ hộ). Cũng dùng để cập nhật giá trị bất động sản, đầu tư. |
| Nhập | `{components.amount-input}` nhập số dư thực tế; hiện trước "Chênh lệch: +/− X" và Số dư mới. |
| Xác nhận | Tạo một Giao dịch điều chỉnh ngày hôm nay `[ASSUMPTION ngày]`; dòng có tag "Điều chỉnh". |
| Báo cáo | Menu ⋮ của Báo cáo có mục "Loại Giao dịch điều chỉnh khỏi Thu/Chi" (có dấu check; Story 4.16, trước đó là công tắc dưới thẻ tóm tắt), mặc định **tắt**. Phạm vi `[ASSUMPTION]`: tóm tắt, breakdown, tab Xu hướng và thực chi ở tab Ngân sách (công tắc chỉ nằm ở tab Báo cáo nhưng áp cho cả ba tab); không đổi Sổ, Home, widget. Khi bật, `scope-note` của dải tổng thêm dòng "Đã loại Giao dịch điều chỉnh". Theo phiên xem `[ASSUMPTION]`. |

**HV-19 Tạo Tài khoản riêng** (FR-13, FR-5)

| Bước | Hành vi |
|---|---|
| Vào | Tab Tài khoản › đoạn Tài khoản riêng › nút "+" trên thanh trên (Story 4.18; trạng thái trống vẫn có "Tạo Tài khoản riêng") → S25 với "Ai xem được" = Chỉ mình tôi, loại = Tiền mặt. Chủ hộ đổi được sang Cả Hộ; Người ghi chỉ có Chỉ mình tôi. |
| Form | Loại (mọi loại thường, Vuong 31/12/2026), tên, tiền tệ (Tài khoản riêng: Tiền chính, Tiền tệ phụ, và nhóm "Loại vàng": Loại vàng của Hộ, Loại vàng riêng của mình, "Tạo Loại vàng riêng…" mở S54 biến thể riêng — chọn một Loại vàng là Tài khoản riêng bằng vàng, §Vàng và giá thị trường), số dư ban đầu (Tài khoản riêng bằng vàng: số lượng ban đầu bằng `{components.quantity-input}`), nhóm (mặc định theo loại; Người ghi không tạo nhóm, tài khoản chưa xếp nhóm hiện theo loại), công tắc "Tài khoản nhận tiền mặc định" (bật sẵn nếu là Tài khoản riêng đầu tiên; không có với Tài khoản riêng bằng vàng `[ASSUMPTION]`). Dòng giải thích: "Chỉ bạn thấy tên, Số dư và Thu/Chi. Người khác (kể cả Chủ hộ) chỉ thấy Chuyển khoản vào/ra với nhãn 'Tài khoản riêng của <tên bạn>', và chuyển tiền cho bạn vào Tài khoản nhận tiền mặc định." `[ASSUMPTION câu chữ]` |
| Sau | Tài khoản riêng hiện trong S29, Home › Số dư, bộ chọn S11 chỉ của chủ Quỹ, với `{components.private-fund-badge}` biến thể chủ Quỹ. Nạp tiền = Chuyển khoản vào Quỹ. |
| Ẩn | Từ S25; bỏ ẩn ở nhóm "Đã ẩn" của S29. Tài khoản đang là mặc định: §Quyền riêng tư › Tài khoản nhận tiền mặc định. |

**HV-20 Khai lại sau khi nhập** (FR-30, FR-7, FR-9, FR-13, FR-16): màn kết thúc của S35 liệt kê việc cần khai lại, mỗi mục là một liên kết tới đúng màn: cài đặt thẻ (S25), Tính vào tổng (S25), Chuyển khoản tính như Chi (S25), Trả góp đang chạy (HV-1 › Gắn Trả góp), Giao dịch định kỳ (S32), Ngân sách (S18), Ghi chú theo ngày (Sổ), ảnh, Mẫu (S31). Minh tạo Quỹ chung "Quỹ chi tiêu nhà" (nếu chưa ánh xạ) và Mẫu "Đi chợ" — điều kiện của UJ-2. Đánh dấu mục đã làm: `[ASSUMPTION]` tự đánh dấu khi màn đích được lưu. Xem lại danh sách sau này: UX-Q7. Nhập từ file sao lưu `.mmbak` (Story 9.5): danh sách ngắn lại — bỏ cài đặt thẻ và Chuyển khoản tính như Chi (đã nhập); Tính vào tổng thành mục "Kiểm lại Tính vào tổng"; Giao dịch định kỳ, Mẫu, Ngân sách, Ghi chú theo ngày chỉ hiện khi bảng tương ứng trong file có dữ liệu; thêm "Tài khoản tiền bằng đơn vị tự tạo (vàng) đã để lại" khi có `[ASSUMPTION]`.

**HV-21 Rời Hộ, chuyển quyền Chủ hộ, xoá Hộ, xoá tài khoản** (FR-6, FR-31, CR-1, CR-10; vị trí H, J)

| Hành động | Điểm vào | Hành vi |
|---|---|---|
| Đổi Vai trò, xoá Thành viên | S22 (Chủ hộ) | Hộp thoại nêu hậu quả; Giao dịch của người bị xoá giữ tên Người tạo (FR-6). Người bị đổi / xoá: §State. |
| Chuyển quyền Chủ hộ | S22 › "Chuyển quyền Chủ hộ" | Xác nhận; Vai trò mới của Chủ hộ cũ: `[ASSUMPTION]` Người ghi. |
| Rời Hộ | Cuối S21, nhóm "Vùng nguy hiểm" | Chủ hộ: nút dẫn tới chọn Chủ hộ mới trước. Mọi người: cảnh báo Tài khoản riêng của mình sẽ bị lưu trữ ẩn danh, không ai đọc được, kể cả chính mình sau khi rời `[ASSUMPTION câu chữ]`. Người cuối cùng: rời = xoá Hộ, hai bước. |
| Xoá Hộ | Cuối S21, nhóm "Vùng nguy hiểm" (Chủ hộ) | Hai bước; nêu số Thành viên và dữ liệu bị xoá. |
| Xoá tài khoản (trong app) | Cài đặt › Tài khoản › Xoá tài khoản (3 chạm từ Home: ⚙ › Cài đặt › Xoá tài khoản, từ Story 4.19) | Bước 1: dữ liệu bị xoá, dữ liệu giữ lại và thời hạn (PRD Q7), Hộ nào sẽ bị xoá; với mỗi Hộ mình là Chủ hộ và còn người khác: chọn Chủ hộ mới (bỏ qua → quy tắc FR-31). Bước 2: xác nhận lần cuối. Còn thay đổi chưa đồng bộ: cảnh báo như S36. Sau xoá, tên trên Giao dịch cũ thành "Thành viên cũ" (FR-31). |
| Rút lại đồng ý | Cài đặt › Giới thiệu & pháp lý | Dẫn vào cùng luồng xoá tài khoản (CR-1). |
| Trang xoá công khai (S8) | URL web | §Đăng nhập và tài khoản. |
**HV-22 Xoá Danh mục** (FR-12, FR-13, FR-5; quyết định của chủ sản phẩm, 07/12/2026). Chỉ Chủ hộ; Người ghi và Người xem không có hành động này (§State › Người ghi).

| Bước | Hành vi |
|---|---|
| Vào xoá | S30: menu ⋮ trên mỗi hàng Danh mục (và nút `button-text` màu `{colors.expense-text}` "Xoá Danh mục" cuối form sửa Danh mục). Danh mục hệ thống không hiện ở S30 nên không xoá được. |
| Xoá: không có Giao dịch | `{components.confirm-dialog}` "Xoá Danh mục Thú cưng?" · "Danh mục này chưa có Giao dịch nào." (Danh mục cha có con: thêm "Cũng xoá N Danh mục con: Chó, Mèo.") · "Huỷ" / "Xoá". Sau xoá: snackbar "Đã xoá Thú cưng" + "Hoàn tác" (thời gian hiện mặc định của snackbar). |
| Xoá: có Giao dịch | Màn con toàn phần (compact) / hộp thoại (expanded) tiêu đề "Xoá Danh mục Ăn uống". Thứ tự: câu "Ăn uống có 1.204 Giao dịch. Chọn Danh mục Chi sẽ nhận các Giao dịch này." (Danh mục cha: số gồm cả Danh mục con, và dòng "Cũng xoá 3 Danh mục con: Đi chợ, Nhà hàng, Cà phê. Muốn giữ Danh mục con nào thì chuyển nó sang Danh mục cha khác trước.") → hàng chọn "Chuyển sang" mở `{components.picker-sheet}` biến thể Danh mục, chỉ Danh mục đang dùng cùng loại, không có chính nó và con của nó; Danh mục con thì chọn sẵn Danh mục cha của nó `[ASSUMPTION]`, còn lại để trống → dòng tóm tắt sau khi chọn "1.204 Giao dịch sẽ chuyển sang Khác. Mẫu, Giao dịch định kỳ và Giao dịch trong Tài khoản riêng của mọi người dùng Ăn uống cũng chuyển theo." (+ "Ngân sách của Ăn uống sẽ bị bỏ." khi có) → nút chính "Chuyển và xoá" (tắt tới khi chọn, lý do "Chọn Danh mục nhận") · "Huỷ". Số Giao dịch chỉ đếm những Giao dịch Chủ hộ thấy, gồm cả Thùng rác `[ASSUMPTION]`. |
| Sau "Chuyển và xoá" | Một lần ghi, chạy cả offline; quay về S30, Danh mục đã biến mất; snackbar "Đã xoá Ăn uống, Giao dịch chuyển sang Khác" + "Hoàn tác". Sổ, báo cáo, Ngân sách tính lại ngay. Hoàn tác trả lại Danh mục (và Danh mục con) và mọi Giao dịch như cũ. |
| Lỗi | Máy chủ từ chối (ví dụ Danh mục nhận vừa bị xoá trên máy khác): §State › Lỗi lưu, Danh mục hiện lại ở S30 với lý do "Danh mục nhận không còn — chọn lại". |

**HV-23 Lối tắt ghi nhanh từ ngoài app** (FR-22, FR-56, FR-2, FR-5; quyết định của chủ sản phẩm, 07/12/2026). Mọi bề mặt dưới đây và widget (HV-14), nhắc (HV-13) chỉ **mở** S11, không lưu gì; không bao giờ hiện số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ hay Hộ.

| Bề mặt | Hành vi |
|---|---|
| Cài đặt › Ghi nhanh (S34, chỉ app Android; Chủ hộ, Người ghi) | Công tắc "Thông báo ghi nhanh" (mặc định tắt `[ASSUMPTION]`; theo thiết bị) + dòng phụ "Hiện nút Chi, Thu, Chuyển khoản trên thanh thông báo". Hàng "Thêm ô vào Cài đặt nhanh" (Android 13+: hộp thoại hệ thống; máy cũ hơn: hướng dẫn "Kéo thanh thông báo xuống, chạm bút sửa, kéo ô Ghi Chi vào") `[ASSUMPTION]`. Người xem, Người ghi tạm khoá: cả nhóm ẩn. |
| Quyền | Bật công tắc (hoặc nhắc ghi sổ) trên Android 13+ khi chưa có quyền: hộp thoại giải thích "OurMoney cần quyền thông báo để hiện nút ghi nhanh. Thông báo không chứa số tiền hay tên." · "Để sau" / "Tiếp tục" → hộp thoại hệ thống. Từ chối: công tắc về tắt, dòng `{components.field-error}` "Thông báo đang bị tắt cho OurMoney" + nút "Mở cài đặt hệ thống". Bị tắt sau đó (quyền hoặc kênh "Ghi nhanh"): lần mở S34 kế tiếp hiện như từ chối; không hỏi lại tự động. |
| S44 Thông báo ghi nhanh | Kênh "Ghi nhanh", mức thấp (không âm thanh, rung, huy hiệu). Tiêu đề "OurMoney", nội dung "Chạm để ghi một khoản"; nút "Chi", "Thu", "Chuyển khoản" (nhãn đọc "Ghi Chi", "Ghi Thu", "Ghi Chuyển khoản"). Nút → S11 đúng tab; chạm thân → S11 tab Chi `[ASSUMPTION]`. Hiện lại sau khởi động lại máy, cập nhật app; bị vuốt bỏ (Android 14+) → hiện lại lần mở app kế tiếp `[ASSUMPTION]`. Đổi ngôn ngữ → nhãn mới. Nút do hệ thống vẽ (chỉ chữ), **không** theo `{components.quick-record-button}` của Home; app không đặt màu. |
| S45 Ô Cài đặt nhanh | Nhãn "Ghi Chi", icon đơn sắc; là nút, không phải công tắc. Chạm khi màn hình khoá → hệ thống đòi mở khoá máy trước → S11 tab Chi. Không được ghi (chưa đăng nhập, Người xem, Người ghi tạm khoá): ô mờ (không dùng được), dòng phụ "Chỉ xem"; chạm vẫn mở app theo cổng bên dưới. |
| S46 Lối tắt biểu tượng app | Android: nhấn giữ biểu tượng → "Ghi Chi", "Ghi Thu", "Chuyển khoản"; kéo ra để ghim. Chỉ có khi được ghi; gỡ khi đăng xuất hoặc mất quyền ghi. Bản web đã cài (Android Chrome): "Ghi Chi", "Ghi Thu" (tên tiếng Việt cố định `[ASSUMPTION]`). Safari iPhone: không có. |
| Cổng khi mở | Chưa đăng nhập → S1 (sau đăng nhập về Home, không tự mở lại form `[ASSUMPTION]`); chưa có Hộ → S3; Người xem / Người ghi tạm khoá (kể cả lối tắt đã ghim, lối tắt bản web) → Home + snackbar "Vai trò Người xem không ghi được Giao dịch"; khoá app bật → S6 rồi S11, form chỉ hiện sau khi mở khoá (FR-2). Đang mở một form khác: form mới mở chồng lên, bản nháp form cũ giữ theo §S11 › Bản nháp `[ASSUMPTION]`. |
| Đăng xuất, rời Hộ, bị xoá | Gỡ thông báo ghi nhanh, gỡ lối tắt Android, ô Cài đặt nhanh về "Chỉ xem" (AD-15). |

## Đồng bộ & offline

| Chủ đề | Hành vi |
|---|---|
| Mô hình | Đọc/ghi qua bộ nhớ máy trước; tự đồng bộ khi có mạng (FR-20, NFR-1). Không có nút "Đồng bộ ngay" `[ASSUMPTION]`. |
| Thay đổi của người khác | Hiện trong ≤ 5 giây khi cả hai có mạng (NFR-2), không cần kéo làm mới, không có thông báo trong app. |
| Dấu chờ | `{components.pending-pill}` chỉ trên máy người ghi; Home "N Giao dịch chờ đồng bộ"; sidebar "N thay đổi chờ đồng bộ". Ẩn khi N = 0. Không bao giờ hiện câu khẳng định "đã cập nhật tất cả". |
| Dải offline | Hiện khi mất mạng ở mọi màn; tự ẩn khi có mạng lại; thông báo một lần mỗi lần đổi. |
| Ghi chú theo ngày, ảnh | Như Giao dịch (FR-55, FR-19). |
| Giao dịch định kỳ | Lần lặp sinh trên máy của Thành viên được ghi khi mở app lúc có mạng; đến hạn lúc mọi máy offline thì sinh khi máy đầu tiên có mạng, đúng ngày giờ (FR-17). Người dùng không thấy bước sinh. |
| Xung đột, từ chối | §State › Xung đột sửa offline; Lỗi lưu. Home gộp thành "N thay đổi cần xem lại". |
| Chuyển khoản vào Tài khoản riêng của người khác lúc offline | Lưu với đích "Tài khoản riêng của Lan"; Quỹ thật được xác định khi đồng bộ (Tài khoản nhận tiền mặc định lúc đó) `[ASSUMPTION — ghi chú cho kiến trúc]`. |
| Đăng xuất | S36 — không bao giờ âm thầm xoá thay đổi chưa đồng bộ (FR-1). |
| Bản web lần đầu | Phải mở một lần lúc có mạng mới ghi offline được (FR-21). |
| Safari iPhone | S5 một lần (K). **Cảnh báo chưa đồng bộ lâu** (addendum §10): khi Giao dịch chờ đồng bộ cũ nhất đã ≥ 24 giờ `[ASSUMPTION: N = 24 giờ]`, dòng chờ đồng bộ trên Home thành `{components.offline-banner}` biến thể cảnh báo, hiện ở mọi màn tới khi đồng bộ: "N Giao dịch chưa đồng bộ hơn 1 ngày. Mở OurMoney khi có mạng để đồng bộ." Chưa thêm vào màn hình chính: thêm câu "Safari có thể xoá dữ liệu nếu 7 ngày không mở" + nút "Thêm vào màn hình chính". |
| Quên PIN | Đăng nhập lại; dữ liệu chưa đồng bộ được giữ (FR-2). |

## Responsive & Platform

| Lớp cửa sổ | Hành vi |
|---|---|
| Compact (< 600dp) | Khung mobile một cột; S11 toàn màn có bàn phím số. |
| Medium (600–839dp) | Khung mobile (bottom-nav, ⚙ trên thanh trên), nội dung giới hạn 680 ở giữa; Tài khoản tiền hai cột; Sổ dùng đầu ghim như compact. Máy tính bảng không phải mục tiêu P1. |
| Expanded (≥ 840dp) | Khung desktop với `{components.sidebar-nav}` (có nút "+ Ghi giao dịch" thay [+]; ở S26/S27 nút điền sẵn Tài khoản tiền đó; mục Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt); nội dung tối đa 1200, màn một cột giữ cột 680, Home hai cột (Story 4.15); Sổ thành bảng (S14) với lọc nhiều điều kiện; form ghi là `{components.record-form-panel}`; bàn phím vật lý (§Interaction › Bàn phím trên desktop). |

Cả dọc và ngang; lớp đổi theo bề rộng hiện tại, trạng thái (form đang nhập, bộ lọc) được giữ khi xoay hay đổi cỡ cửa sổ.

| Nền tảng | Khác biệt |
|---|---|
| App Android | Widget (HV-14); nhắc cục bộ chạy offline (HV-13); khoá bằng PIN hoặc vân tay; ẩn nội dung ở màn đa nhiệm khi khoá bật (FR-2); bảng chia sẻ hệ thống cho Lời mời và file xuất; cỡ chữ theo hệ thống. |
| Web điện thoại (Android Chrome, Safari iPhone) | Ngang bằng §9.1 **trừ widget**; ghi từ Mẫu ≤ 3 thao tác (FR-16, FR-21); cài PWA; khoá PIN, sinh trắc qua WebAuthn khi có; nhắc ở mức cố gắng. |
| **Khả năng tiếp cận trên bản web** | `[ASSUMPTION — UX-Q19, ghi chú cho kiến trúc]` (1) Cây semantics của Flutter web **bật ngay khi khởi động**, không cần người dùng VoiceOver/TalkBack tìm nút "Enable accessibility". (2) Safari iPhone không chuyển cỡ chữ hệ thống (Dynamic Type) cho trang web: phóng to chữ trên web dựa vào zoom trình duyệt (Safari "aA", Ctrl/Cmd +) tới 200%, bố cục reflow tới 320 CSS px. (3) Cài đặt "Cỡ chữ" trong app (Cài đặt › Hiển thị, 100–200%, mọi nền tảng; trên app native mặc định theo cỡ chữ hệ thống) để đạt NFR-11 trên iPhone web — Vương chốt 25/11/2026, đã thêm vào PRD NFR-11 (đóng phần (b) của UX-Q19). (4) Chế độ màu cưỡng bức / tương phản cao của hệ điều hành trên desktop không áp được cho nội dung vẽ bằng canvas: giới hạn đã biết. |
| Giới hạn Safari iPhone | Dữ liệu có thể bị xoá sau 7 ngày không mở nếu chưa thêm vào màn hình chính; thông báo/nhắc chỉ khi đã thêm và iOS ≥ 16.4; không có widget (addendum §10). UX bù bằng S5, cảnh báo chưa đồng bộ lâu (§Đồng bộ) và HV-13. |
| Ăn uống | Cùng ba lớp cửa sổ; bố cục từng lớp ở §Ăn uống › Cỡ màn. Galaxy Fold mở = medium, gập = compact; iPad dọc = medium, ngang = expanded. Gửi danh sách: bảng chia sẻ Android, Web Share API hoặc chép vào bộ nhớ tạm trên web. |
| Web máy tính | Phục vụ đối chiếu (UJ-3): bảng, nhiều bộ lọc, thẻ tóm tắt theo Tài khoản tiền; chạy độc lập, không cần điện thoại (FR-21). |
| iOS app | P3 — ngoài spine này. |
| Quảng cáo (P3) | Gói Miễn phí (§Quảng cáo ở Gói Miễn phí); bản web chỉ có `ad-banner-slot` (AdSense, 29/12/2026). |

**Hiệu năng (Epic 20; Vuong yêu cầu 12/12/2026).** App phải nhanh và mượt trên điện thoại tầm trung với sổ nhiều năm (NFR-5). Mọi danh sách dài (Sổ, kết quả tìm/lọc, "Giao dịch gần đây", S24, S26, S33, S30, bảng chọn Danh mục / Tài khoản tiền / icon, Báo cáo, S31, S32, Ngân sách, S14) chỉ dựng phần trong tầm nhìn; một thay đổi (ghi, sửa, đồng bộ xong) chỉ dựng lại phần hiển thị nó; ô tìm của bộ chọn icon lọc sau khi ngừng gõ ~200 ms `[ASSUMPTION]`. Tối ưu **không đổi gì người dùng thấy**: không thiết kế lại, thứ tự, nội dung, tiêu điểm, nhãn đọc, chạm và phím tắt giữ nguyên. **Thanh trên, thanh dưới và `{components.bottom-action-bar}` giữ nền mờ (làm mờ nội dung cuộn phía sau) đúng như hiện nay** — quyết định của Vuong, không đổi để lấy hiệu năng.

**Hiệu năng (Epic 20; Vuong yêu cầu 12/12/2026).** App phải nhanh và mượt trên điện thoại tầm trung với sổ nhiều năm (NFR-5). Mọi danh sách dài (Sổ, kết quả tìm/lọc, "Giao dịch gần đây", S24, S26, S33, S30, bảng chọn Danh mục / Tài khoản tiền / icon, Báo cáo, S31, S32, Ngân sách, S14) chỉ dựng phần trong tầm nhìn; một thay đổi (ghi, sửa, đồng bộ xong) chỉ dựng lại phần hiển thị nó; ô tìm của bộ chọn icon lọc sau khi ngừng gõ ~200 ms `[ASSUMPTION]`. Tối ưu **không đổi gì người dùng thấy**: không thiết kế lại, thứ tự, nội dung, tiêu điểm, nhãn đọc, chạm và phím tắt giữ nguyên. **Thanh trên, thanh dưới và `{components.bottom-action-bar}` giữ nền mờ (làm mờ nội dung cuộn phía sau) đúng như hiện nay** — quyết định của Vuong, không đổi để lấy hiệu năng.

## Câu hỏi mở

Trạng thái mỗi câu; owner, thời điểm xem lại và có chặn kiến trúc hay không ở §Sổ giả định.

1. ~~**UX-Q1 — UJ-2 `350+42`.**~~ Đã đóng: PRD UJ-2 giờ gõ `350000+42000` bằng phím `000`.
2. ~~**UX-Q2 — Mock 01–05 theo mô hình Quỹ cũ** (= DESIGN O-9).~~ Đã đóng 25/11/2026: 9 màn chính vẽ lại, được duyệt, chuyển sang `mockups/` và link tại từng bề mặt / bước luồng. Phần còn lại: mock S11 ở 200% chữ chưa vẽ (§Sổ giả định).
3. ~~**UX-Q3 — Hiển thị Chi âm.**~~ Đã đóng (người dùng): xem HV-5. Phần còn lại: Thu âm → UX-Q24.
4. ~~**UX-Q4 — Xu hướng và Ngân sách trong Báo cáo.**~~ Đã đóng (Vương, 25/11/2026): ba tab trên cùng Báo cáo · Xu hướng · Ngân sách (§IA › Báo cáo). Còn `[ASSUMPTION]`: cửa sổ 6 Kỳ của Xu hướng, tab nhớ trong phiên.
5. **UX-Q5 — Nhãn giao diện:** ~~nhãn tiếng Việt thanh dưới~~ đã chốt (Vuong, 08/12/2026): *Trang chủ · Sổ · Báo cáo · Tài khoản*, hub "Hộ và Cài đặt" sau nút ⚙ (Story 4.19). Còn mở: nhãn tiếng Anh "Remaining", "Adjustment", "Accounts".
6. ~~**UX-Q6 — Cảnh báo chưa đồng bộ lâu trên Safari iPhone.**~~ Đã có quy tắc (§Đồng bộ); chỉ còn N = 24 giờ là `[ASSUMPTION]`.
7. **UX-Q7 — Xem lại danh sách việc khai lại sau khi nhập** ở đâu sau khi rời màn kết thúc.
8. **UX-Q8 — Xuất từ Sổ đang lọc:** theo bộ lọc hay chỉ theo khoảng thời gian.
9. **UX-Q9 — Trả góp khi đổi Tài khoản tiền** của khoản Chi gốc khỏi thẻ (sửa đơn hoặc hàng loạt): chặn, hay huỷ kế hoạch kèm cảnh báo.
10. **UX-Q10 — Widget:** hai widget theo FR-22 đã có đặc tả (HV-14). Còn mở: kiểu widget thứ ba của MM 4.13.3 có vào P1 không; chạm Mẫu trên widget có lưu thẳng không ("ghi bằng một chạm" của FR-22); kích thước. Kiểm tra trên máy đang dùng MM.
11. ~~**UX-Q11 — Hai Tài khoản riêng của cùng một người.**~~ Đã đóng (người dùng, PRD FR-13): một đích "Tài khoản riêng của <tên>", vào Tài khoản nhận tiền mặc định. Chi tiết còn lại: UX-Q23.
12. **UX-Q12 — Làm tròn** khi phép chia cho ra số lẻ ở tiền tệ không có thập phân (tạm: làm tròn, cảnh báo "đã làm tròn").
13. **UX-Q13 — Số dư cuối trên thẻ S14** có ghi chú rằng nó gồm thay đổi chờ đồng bộ không.
14. **UX-Q14 — Chuyển khoản tính như Chi trên thẻ theo Tài khoản tiền:** tạm đếm ở Chi, không ở Chuyển khoản ra.
15. ~~**UX-Q15 — Hệ UI.**~~ Đã đóng: Material 3 + tuỳ biến theo DESIGN.md.
16. ~~**UX-Q16 — Điểm ngắt cửa sổ.**~~ Đã đóng: lớp kích thước Material 3, cùng số ở hai spine.
17. ~~**UX-Q17 — Thành phần chưa có token.**~~ Đã đóng: confirm-dialog, offline-banner, role-chip, carry-over-row, net-worth-chart, batch-action-bar, account-group-header và các thành phần form ghi đã có trong DESIGN.md.
18. **UX-Q18 — Carry-over trên Period card Home và widget tổng.** FR-54 chỉ nói các cách xem sổ; tạm không gồm. Gồm (như Sổ › Tổng kết) hay không (như Báo cáo)?
19. **UX-Q19 — Khả năng tiếp cận trên iPhone web (NFR-11).** Cho PM và kiến trúc: (a) bật semantics ngay khi khởi động (ảnh hưởng chọn renderer / hiệu năng Flutter web); (b) ~~có thêm "Cỡ chữ" trong app không~~ — đã chốt: có (Cài đặt › Hiển thị). Còn mở cho kiến trúc: (a).
20. **UX-Q20 — "Số phần đã trả" khi gắn Trả góp cho khoản Chi đã nhập:** FR-30 nói nhập tay, FR-53 nói tính từ chu kỳ sao kê đã chốt. Tạm: tính sẵn, không sửa tay. PM chọn. **Ghi chú cho PM (từ mockup S27):** theo FR-53, "đã trả x/n" đếm một phần ngay khi nó đến hạn trong một Chu kỳ sao kê đã chốt, trong khi phần đó có thể vẫn nằm trong Số phải trả chưa trả (ví dụ "đã trả 3/6" trong khi phần thứ 3 còn trong Số phải trả 2.500.000 ₫). Tạm giữ nhãn "đã trả x/n" như FR-53; PM xem có đổi thành "đã đến hạn x/n" không.
21. **UX-Q21 — Mẫu và Giao dịch định kỳ có Đích là Tài khoản riêng của người khác** (ví dụ tiền tiêu vặt hằng tháng Minh chuyển cho Lan). Theo FR-13, Giao dịch định kỳ có Tài khoản riêng chỉ do máy của chủ Quỹ sinh. Tạm: chặn. PM chọn: chặn, hay cho phép và định nghĩa máy nào sinh.
22. **UX-Q22 — Xác minh email khi tạo tài khoản email:** bắt buộc trước khi dùng, hay gửi nhưng không chặn (tạm).
23. **UX-Q23 — Tài khoản nhận tiền mặc định khi Quỹ đó bị lưu trữ / xoá:** tạm buộc chọn mặc định mới; không còn Tài khoản riêng nào thì biến khỏi bộ chọn của người khác.
24. **UX-Q24 — Hiển thị Thu âm** (tạm `−X ₫` `{colors.expense-text}` + tag "Giảm thu"); kiểm tra MM 4.13.3.
25. ~~**UX-Q25 — Phí chuyển khoản trong Sổ.**~~ Đã đóng (mockup được duyệt 25/11/2026: Home, Sổ mobile, bảng S14): một dòng Chuyển khoản có dòng phụ "Phí −3.300 ₫" dưới số tiền, không có dòng Chi "Phí" riêng; phí vẫn vào tổng Chi ngày, thẻ theo Tài khoản tiền và Danh mục "Phí" ở Báo cáo.
26. ~~**UX-Q26 — Bảng màu biểu đồ** (= DESIGN O-3).~~ Đã đóng (người dùng, 25/11/2026): V1 "Rực rỡ, không cam" — `{colors.chart-1}`..`{colors.chart-8}` theo thứ tự Danh mục, `{colors.chart-line}`, có cặp `-dark`; không amber. Chi tiết và giới hạn ở DESIGN.md › Colors › Bảng màu biểu đồ.
27. **UX-Q27 — `primary-container` trùng `primary`** (= DESIGN O-4).
28. **UX-Q28 — Biểu đồ có theo màu icon Danh mục không** (= DESIGN O-11, đặt 10/12/2026). Từ Story 4.21 icon Danh mục có họ màu; biểu đồ Báo cáo vẫn dùng `chart-*`. Tạm giữ biểu đồ như cũ `[ASSUMPTION]`; Vuong chưa quyết.
29. **UX-Q29 — Lối vào Đám tiệc:** mục trong hub "Hộ và Cài đặt" (nút ⚙ trên thanh trên; desktop: mục sidebar "Hộ và Cài đặt"; Story 4.19) (tạm) hay đặt trong Báo cáo như tab thứ tư? Không thêm tab bottom-nav.
30. **UX-Q30 — Đám tiệc trên Home:** có thẻ "Đám tiệc sắp tới" khi còn ≤ 30 ngày không (tạm: không, giữ Home gọn).
31. **UX-Q31 — Dải giá mới trên S24:** chỉ Chủ hộ thấy và bỏ qua được (tạm), hay không có dải, chỉ có ở S23/S52?
32. **UX-Q32 — Icon Tài khoản vàng:** Material Symbols Rounded `toll` (tạm) hay icon khác; Material Symbols không có thỏi vàng.
33. **UX-Q33 — "Lưu & tiếp"**: quyết định 11/12/2026 nói không có video khi bấm "Lưu & tiếp", nhưng S11 chưa có nút này (Money Manager có "Tiếp tục"). Quy tắc giữ sẵn cho khi có nút; có thêm nút này không là câu hỏi riêng.
34. **UX-Q34 — Thẻ native ở Home đẩy "Số dư" xuống:** thẻ nằm dưới "Giao dịch gần đây" đúng như đã chốt, nên đẩy phần "Số dư" xuống một hàng (không đẩy Period card hay "Ghi nhanh"). Giữ, hay chuyển thẻ xuống cuối Home sau "Số dư"? Tạm giữ dưới "Giao dịch gần đây" `[ASSUMPTION]`.
35. **UX-Q35 — Trang quản trị chỉ trên bản web?** Tạm có (không có trên app Android) `[ASSUMPTION]`. Vuong xác nhận.
36. **UX-Q36 — Lối vào Ăn uống:** mục trong hub "Hộ và Cài đặt" + thẻ Home (tạm), hay một ô riêng ở thanh dưới khi module bật (đổi khung 5 ô đã chốt). (UX-Q33…UX-Q35 do các nhánh tài liệu khác dùng.)
37. **UX-Q37 — Tab trong module Ăn uống:** `primary-tabs` Hôm nay · Đi chợ · Cá nhân (tạm, như S49 và Báo cáo) hay `segmented-control`.
38. **UX-Q38 — Vị trí thẻ "Hôm nay ăn gì" trên Home:** ngay sau Period card (tạm) hay cuối Home; giờ đổi bữa kế tiếp (10:00 / 14:00 / 17:00, tạm).
39. **UX-Q39 — Mục "Mua sẵn / ăn ngoài" ở Đi chợ:** hiện riêng cuối danh sách, không có ô Đã mua (tạm, như file Excel) hay bỏ hẳn (= PRD Q-NUT-3).
40. **UX-Q40 — "Danh sách Kỳ" có banner** (đặt 11/12/2026, Epic 17; trước là UX-Q32, đổi số vì PR #73 đã dùng UX-Q32): tạm hiểu là Sổ › Tuần và Tháng (danh sách `period-row`) `[ASSUMPTION]`. Vuong xác nhận.

## Sổ giả định

**Quy tắc mặc định:** mọi `[ASSUMPTION]` trong DESIGN.md và EXPERIENCE.md **không** có dòng riêng dưới đây → owner **Vương**, xem lại **"khi làm màn đó"**, **không** chặn kiến trúc hay epics. Dòng dưới đây là các câu hỏi mở và các giả định có tác động lớn hơn. "Chặn KT" = phải chốt trước khi bắt đầu kiến trúc.

| Mục | Ở đâu | Owner | Xem lại | Chặn KT |
|---|---|---|---|---|
| UX-Q19 semantics bật khi khởi động trên web (cỡ chữ trong app đã chốt) | Responsive & Platform | Vương / kiến trúc | trước kiến trúc | **Có** |
| Bản nháp form giữ qua khoá app / tải lại web / Android dừng app | §S11 › Bản nháp | Vương | trước kiến trúc | Không — ghi chú cho kiến trúc (kho nháp cục bộ) |
| Báo "bản sửa của bạn không được giữ" | §State › Xung đột | Vương | trước kiến trúc | Không — ghi chú cho kiến trúc (máy phải biết bản sửa của mình bị thay) |
| Chuyển khoản offline vào "Tài khoản riêng của <tên>": máy chủ xác định Tài khoản nhận tiền mặc định khi đồng bộ; người khác chỉ biết định danh mức Thành viên | §Đồng bộ, §Quyền riêng tư | Vương | trước kiến trúc | Không — quyết định đã có, kiến trúc cần thực hiện |
| Bị xoá khỏi Hộ: xuất thay đổi chưa đồng bộ ra file | §State | Vương | trước kiến trúc | Không |
| Nhập file là một lần ghi trọn vẹn; xuất file từ dữ liệu trên máy | §State › Nhập, Xuất | Vương | trước kiến trúc | Không |
| Giới hạn số tiền tối đa; số ảnh / dung lượng ảnh | §Interaction, §State | Vương | trước kiến trúc | Không |
| UX-Q22 xác minh email | §Đăng nhập | Vương (PM) | trước kiến trúc | Không |
| UX-Q9 Trả góp khi đổi Tài khoản tiền | HV-1 | Vương (PM) | trước epics | Không |
| UX-Q10 widget: kiểu thứ ba, chạm Mẫu lưu thẳng, kích thước | HV-14 | Vương | trước epics | Không |
| UX-Q12 làm tròn | §Interaction | Vương | trước epics | Không |
| UX-Q14 Chuyển khoản tính như Chi trên thẻ theo Tài khoản tiền | Component Patterns | Vương | trước epics | Không |
| UX-Q18 Carry-over trên Home / widget | HV-9 | Vương (PM) | trước epics | Không |
| UX-Q20 số phần Trả góp đã trả; nhãn "đã trả x/n" so với Số phải trả chưa trả (ghi chú cho PM) | HV-1, S27 | Vương (PM) | trước epics | Không |
| UX-Q21 Mẫu / Định kỳ vào Tài khoản riêng của người khác | §Quyền riêng tư | Vương (PM) | trước epics | Không (tạm chặn) |
| UX-Q23 Tài khoản nhận tiền mặc định bị lưu trữ / xoá | §Quyền riêng tư | Vương | trước epics | Không |
| Số dư và tổng gồm thay đổi chờ đồng bộ | §State | Vương | trước epics | Không |
| Nút ẩn (không mờ) với Người xem; Người ghi xem Cài đặt Hộ chỉ đọc | §State | Vương | trước epics | Không |
| Phạm vi công tắc loại Giao dịch điều chỉnh | HV-18 | Vương | trước epics | Không |
| Danh sách thời gian hỏi lại; độ dài PIN | §Đăng nhập, Accessibility Floor | Vương | trước epics | Không |
| N = 24 giờ cho cảnh báo chưa đồng bộ lâu | §Đồng bộ | Vương | trước epics | Không |
| Mock S11 ở 200% chữ chưa vẽ | Accessibility Floor › S11 ở 200% | Vương | khi làm màn đó (story S11) | Không |
| Gán màu biểu đồ cho Danh mục thứ 9+ / do Người dùng tạo, gồm "Phí" và mỗi dòng Chuyển khoản tính như Chi (xoay vòng `chart-1`… + vân chéo `repeatPattern`; "Khác" luôn `chart-8`) | DESIGN Colors › Bảng màu biểu đồ | Vương | khi làm màn đó (story Báo cáo) | Không |
| Màu gờ Ghi chú theo ngày: sáu màu `accentPalette` (chart-1, 3, 5, 6, 7, 8), mặc định `outline` (= DESIGN O-10) | DESIGN day-note-card, HV-10 | Vương | khi làm màn đó (S15) | Không |
| Tab Xu hướng: cửa sổ 6 Kỳ kết thúc ở Kỳ đang chọn; tab Báo cáo nhớ trong phiên; đổi tab giữ khoảng | §IA › Báo cáo, HV-8 | Vương | khi làm màn đó (story Báo cáo) | Không |
| Menu ⋮ của Sổ mobile chỉ có "Chọn" và "Xuất" (không có lối tắt Notes) | §Interaction › Chọn nhiều | Vương | khi làm màn đó (story Sổ) | Không |
| Nhãn "Vừa thêm" trên S14 mất khi rời Book hoặc tải lại | §Interaction › Bàn phím trên desktop | Vương | khi làm màn đó (story S14) | Không |
| Hình thị giác của `primary-tabs` (Báo cáo) chưa có mock | DESIGN primary-tabs | Vương | khi làm màn đó (story Báo cáo) | Không |
| Vàng: dải giá mới chỉ Chủ hộ, bỏ qua được (UX-Q31); Tài khoản riêng bằng vàng: đầu màn S52 ở chi tiết Quỹ, không công tắc Tài khoản nhận tiền mặc định; Loại vàng riêng: câu chữ S54 biến thể riêng, không ở S23, không Tự áp dụng, chỉ chuyển ra tới Tài khoản riêng của mình (nhóm "Vàng", khoá đơn vị, có Tài khoản riêng bằng vàng, mọi Thành viên tạo được Loại vàng riêng đã được Vuong xác nhận 08/12); icon `toll` (UX-Q32); mức đổi bằng chữ không màu; không thông báo đẩy về giá | §Vàng và giá thị trường | Vương | khi làm màn đó (Epic 16) | Không |
| Đám tiệc: lối vào ⚙ › Đám tiệc, desktop qua mục sidebar "Hộ và Cài đặt" (UX-Q29); không thẻ trên Home (UX-Q30); ba tab Tổng quan · Chi phí · Khách mời; Có đến mặc định theo ngày tổ chức; tên gợi ý khi để trống | §Đám tiệc | Vương | khi làm màn đó (Epic 15) | Không |
| UX-Q5, UX-Q7, UX-Q8, UX-Q13, UX-Q24, UX-Q27 | Câu hỏi mở | Vương | khi làm màn đó | Không |
| Vai trò `[ASSUMPTION]` của chế độ tối, màu inverse; `primary-fixed-dark` `#9CF2E8` trông chói trên nền tối (icon chip Mẫu) — kiểm tra | DESIGN frontmatter | Vương | khi làm màn đó (màn tối đầu tiên) | Không |
| Bộ cặp màu Thu/Chi tự chọn | DESIGN Colors, Accessibility Floor | Vương | khi làm màn đó (S34) | Không |
| Ngưỡng cỡ chữ 130% / 175% cho Lịch và nhãn Lưu | Accessibility Floor | Vương | khi làm màn đó | Không |
| Bố cục gọn (Story 4.13–4.19): đầu Sổ không ghim khi cao hơn 40% cửa sổ; Home thu gọn Số dư theo nhóm, trạng thái riêng với S24; Home hai cột từ 960; biểu đồ tài sản ròng thu gọn mặc định, ẩn khi < 3 Kỳ | §IA › Home, Component Patterns | Vương | khi làm story đó | Không |
| Tự mở Danh mục: "gõ xong" = nút "Xong" / Enter / Tab; trên web không biết trình đọc màn hình có bật | §S11 › Tự mở Danh mục | Vương | Story 4.17; kiểm trên máy Money Manager (Phụ lục C của rà soát UX) | Không |
| Hub "Hộ và Cài đặt" không có bottom-nav; đường cũ `/household/accounts`, `/household/funds` chuyển tới tab Tài khoản | §IA › Khung điều hướng | Vương | Story 4.19 | Không |
| Chạm dòng Giao dịch mở S12 (không mở thẳng form sửa như có thể Money Manager làm) — cần kiểm trên máy Money Manager | §Danh mục bề mặt S12 | Vương | sau Story 4.17 | Không |
| Thông báo chung (Story 12.9): công tắc mặc định bật, theo thiết bị, vị trí nhóm "Thông báo"; kênh mức mặc định; app đang mở vẫn hiện thông báo; banner ẩn theo máy, CTA không tự ẩn, không live region; ba nhóm nhận | §Thông báo chung từ OurMoney | Vương | Story 12.9 | Không |
| Ghi nhanh ba ô và Sổ tối (Story 4.20, Sprint Change Proposal 10/12/2026): nhãn tiếng Anh ô "Expense", "Income", "Transfer"; glyph Symbols weight 400 trên vòng màu; chỉ khối `day-group` đổi nền ở chế độ tối, các thẻ khác chưa (DESIGN O-12); không thêm đường kẻ dưới tiêu đề ngày | §IA › Home, Component Patterns | Vương | sau Story 4.20 trên bản dev | Không |
| Màu icon Danh mục (Story 4.21): biểu đồ không đổi theo màu icon (UX-Q28); Rules chỉ nhận ba giá trị `by_category`, `by_kind`, `mono`; họ màu của vài icon khác nhóm picker (baby → indigo, receipt → teal, sparkle và scissors → pink); Danh mục Chi có icon họ green vẽ slate | DESIGN Colors › Màu icon Danh mục | Vương | review Story 4.21 | Không |
| Calm Layers (Epic 19, Sprint Change Proposal 11/12/2026): Xoá tài khoản vào nhóm "Vùng nguy hiểm" cuối S34; Rời Hộ, Xoá Hộ giữ ở S21 (không dời sang Cài đặt Hộ như bản web của mockup); S12 thứ tự tiêu điểm Sao chép → nội dung → Xoá → Sửa; `segmented-control` đổi đoạn bằng ←/→; hero S24 chạm mở biểu đồ như hàng tóm tắt cũ; giới hạn tương phản núm / rãnh và ô nhập / thẻ (DESIGN O-14) | §Component Patterns, §IA, DESIGN Colors | Vương | khi duyệt Story 19.2–19.5 | Không |
| Quảng cáo Gói Miễn phí (Epic 17): "Danh sách Kỳ" = Sổ › Tuần, Tháng (UX-Q40); banner cả hai đoạn của tab Tài khoản; thẻ native chỉ hiện khi đã tải lúc màn dựng; Kỳ ít hơn 8 ngày có Giao dịch không có thẻ; không thẻ ở kết quả tìm/lọc; ✕ ẩn cả thẻ Home lẫn Sổ 24 giờ theo máy; link "Bỏ quảng cáo" ẩn khi chưa có màn Gói, banner không có link; nhãn "QC" trung tính (DESIGN O-15); chờ xác nhận thưởng 60 giây; thẻ dưới "Giao dịch gần đây" đẩy "Số dư" xuống (UX-Q34) | §Quảng cáo ở Gói Miễn phí | Vương | trước Story 17.2 | Không |
| Gói, mã ưu đãi, trang quản trị (Epic 18): S55 ở Cài đặt › Gói tới khi có màn Gói; trang quản trị chỉ bản web (UX-Q35); tìm người dùng theo email, không liệt kê hết; không hiện tên Hộ; đăng nhập lại sau 15 phút cho thao tác thay đổi; câu chữ lỗi đổi mã; câu "Liên hệ hỗ trợ" khi bị thu hồi | §Gói, mã ưu đãi và trang quản trị | Vương | trước Story 18.1 | Không |
| Ăn uống (Epic 21–23, Sprint Change Proposal 13/12/2026): lối vào hub + thẻ Home (UX-Q36, UX-Q38), `primary-tabs` (UX-Q37), mục Mua sẵn / ăn ngoài (UX-Q39); vòng chạm icon trạng thái món; S62 lưu khi đóng; chép thực đơn một ngày; dòng đã mua xuống cuối nhóm; định dạng chữ Gửi danh sách; thông báo một lần cho người được gắn hồ sơ; Người xem tự ghi món và cân của mình (đã chốt) nhưng không đánh dấu Đã mua, không sửa mục tiêu của mình, xoá được món phát sinh của mình; Người ghi tạm khoá như Người xem | §Ăn uống | Vương | khi làm màn đó (Epic 21–23) | Không |
