# Sprint Change Proposal — Tiêu đề ngày chạm để ghi và điền sẵn Tài khoản tiền

- **Ngày:** 08/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** thiết kế và mọi giả định đã duyệt (Vuong xác nhận các giả định ngày 08/12/2026); thiết kế đã duyệt (Vuong, 08/12/2026, so với cách xem Ngày của Money Manager); đã áp dụng vào DESIGN.md, EXPERIENCE.md, epics.md, sprint-status.yaml. Các điểm `[ASSUMPTION]` ở mục 6 chờ Vuong xác nhận.
- **Phân loại:** Minor (thêm Story 4.12 vào Epic 4, sau Story 4.11; đổi giao diện tiêu đề ngày và thêm điền sẵn khi mở form ghi; không đổi FR, AD hay dữ liệu)
- **Liên quan:** [sprint-change-proposal-2026-12-08-record-buttons.md](sprint-change-proposal-2026-12-08-record-buttons.md) (Story 4.11, nút `sidebar-record-button` mà story này dùng). Proposal này là file riêng để mỗi story có một proposal.

## 1. Tóm tắt vấn đề

**Nguồn:** Vuong so cách xem Ngày của OurMoney với Money Manager (Android 4.13.3), 08/12/2026. Loại: yêu cầu từ người dùng về một tính năng chung với Money Manager, nên quy tắc Money Manager áp dụng (AGENTS.md, PRD §0).

**Money Manager làm gì:**

- Tiêu đề ngày dễ liếc: số ngày lớn, chip thứ có màu (Chủ nhật đỏ, Thứ Bảy xanh), "11.2026" nhỏ, Thu/Chi của ngày bên phải.
- Chạm tiêu đề ngày mở form thêm với ngày đó.
- Trong chi tiết một tài khoản, nút [+] và tiêu đề ngày mở form với ngày đó và tài khoản đó đã điền.

**OurMoney hiện tại** (code ở nhánh này):

- `lib/presentation/book/day_group_header.dart`: `day-group-header` là một dòng "Thứ Bảy, 28/11/2026" `label-lg` với chấm `primary` và Thu/Chi của ngày; không chạm được.
- `lib/presentation/accounts/account_detail_screen.dart`: S26 (và S27, cùng màn) liệt kê Giao dịch của riêng Tài khoản tiền đó theo Ngày/Tháng/Năm, với `_DayHeading` riêng (cùng kiểu chấm + một dòng, kèm "Số dư cuối ngày").
- `lib/presentation/record/open_record_form.dart`: `openRecordForm` chỉ nhận `kind`, `templateId` và `transferPrefill` (nút "Trả" của thẻ, Story 7.2); không có cách điền sẵn ngày hay Tài khoản tiền.

## 2. Quyết định (Vuong đã duyệt, 08/12/2026)

1. **Kiểu tiêu đề ngày mới** (`day-group-header`): số ngày lớn (`headline-lg`), chip thứ (vi CN, T2…T7; en Sun, Mon…Sat), tháng.năm nhỏ ("11.2026"); Thu và Chi của ngày căn phải, thẳng cột số tiền của các hàng; màu Thu/Chi vẫn là cặp Người dùng chọn (`income-text`, `expense-text`, Story 13.1). Giữ chỉ báo "Hôm nay". Giữ quy tắc chữ lớn và màn hẹp.
2. **Chạm cả tiêu đề ngày** mở S11 (expanded: `record-form-panel`) tab Chi, `occurred_on` = ngày đó, `occurred_at` = ngày đó với giờ hiện tại (chỉ để sắp xếp). Icon nhỏ `add_circle` để dễ thấy. Trình đọc màn hình: vẫn là heading, đồng thời là nút "Ghi giao dịch ngày 28/11/2026". Người xem và Người ghi tạm khoá: không chạm được, không có icon. Ghi chú theo ngày (Story 11.3) không mở từ tiêu đề.
3. **Điền sẵn theo ngữ cảnh** ở S26 và S27: mọi lối ghi ([+] trên mobile, `sidebar-record-button` của Story 4.11 trên desktop, tiêu đề ngày) điền sẵn Tài khoản tiền đó (Chi/Thu: Tài khoản tiền của Giao dịch; Chuyển khoản: Nguồn); tiêu đề ngày điền thêm ngày.
4. **Phạm vi:** Sổ › Ngày, nhóm ngày ở S26, S27; bảng Sổ desktop nếu có tiêu đề ngày.
5. **Bản nháp và lối vào ghi nhanh (AD-28):** quyết định nhất quán, đánh dấu `[ASSUMPTION]` khi cần; mở rộng `openRecordForm` và route bằng tham số tuỳ chọn `date`, `accountId`.
6. **Ngoài phạm vi:** gom các hàng của một ngày vào một thẻ có đường chia như Money Manager (để sau).

**Chọn token cho chip thứ** (yêu cầu: không mã hex, không token màu mới, Chủ nhật và Thứ Bảy có tông riêng):

| Chip | Nền | Chữ | Vì sao |
|---|---|---|---|
| Chủ nhật | `error-container` | `on-error-container` | Đỏ nhạt như Money Manager. Không dùng `expense`/`expense-text`, vì từ Story 13.1 Người dùng đổi được cặp Thu/Chi và chip sẽ đổi theo. `error-container` là màu ngữ nghĩa cố định, không đổi theo chủ đề; tương phản 7,24:1 cả sáng lẫn tối (bảng tương phản của DESIGN) |
| Thứ Bảy | `primary-fixed` | `on-primary-fixed-variant` | Theo chủ đề màu đang chọn (Story 1.11), giống vai trò "xanh" của Money Manager; nhạt hơn `primary-container` (trong chủ đề A `primary-container` trùng `primary`, xem DESIGN O-4); cặp này 7,25:1 ở chủ đề A |
| Thứ Hai–Thứ Sáu | `surface-container-highest` | `on-surface-variant` | Trung tính |

Chip chỉ trang trí: thứ luôn có chữ trên chip và được đọc đủ chữ, nên màu không phải tín hiệu duy nhất. `contrast_test` phải kiểm cả ba cặp ở mọi chủ đề miễn phí, sáng lẫn tối.

**Kiểm "bảng Sổ desktop có tiêu đề ngày không":** không. DESIGN `book-table` có cột Ngày, không nhóm theo ngày; EXPERIENCE S14 cũng vậy. Nên lối chạm tiêu đề ngày không có ở S14; desktop ghi bằng "+ Ghi giao dịch" (sidebar) và "Giao dịch mới" (đầu trang Book) của Story 4.11. Medium (600–839) vẫn là S13 có tiêu đề ngày.

**Kiểm "có màn chi tiết Quỹ không":** không có màn riêng. Quỹ là Tài khoản tiền loại Quỹ (FR-13) và có chi tiết theo ngày/tháng/năm như mọi Tài khoản tiền, tức là S26 (mở từ S24). S29 hiện chỉ mở form sửa Quỹ. Vì vậy quy tắc S26 áp cho Quỹ chung và Quỹ riêng của chính mình mà không cần thêm gì. Nếu sau này S29 mở chi tiết Quỹ, đó là S26 và theo cùng quy tắc `[Vuong xác nhận 08/12]`.

**Money Manager parity:** áp dụng (cách xem Ngày và chi tiết tài khoản là tính năng chung, FR-25, FR-7). Hình thức vẫn theo DESIGN.md: token màu, chữ và bo góc của OurMoney; chỉ bố cục tiêu đề ngày theo Money Manager.

## 3. Phân tích ảnh hưởng (checklist)

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story gây ra | [x] | Không phải story lỗi; so sánh với Money Manager sau Story 3.x (Sổ Ngày), Story 7.x (S26/S27) |
| 1.2 Loại vấn đề | [x] | Yêu cầu mới từ chủ sản phẩm, theo quy tắc Money Manager |
| 1.3 Bằng chứng | [x] | Mục 1 |
| 2.1 Epic hiện tại | [x] | Epic 4 (in-progress) nhận thêm Story 4.12, sau 4.11 (cần `sidebar-record-button`) |
| 2.2–2.5 Epic khác | [x] | Epic 11 Story 11.3: bỏ tiêu đề nhóm ngày khỏi lối tạo Ghi chú theo ngày. Epic 12 Story 12.2: danh sách cho phép của AD-28 không đổi. Epic 13 Story 13.1: tổng ngày đã dùng `income-text`/`expense-text` nên tự theo màu Người dùng chọn; chip không phụ thuộc. Không epic nào bị bỏ hay đổi thứ tự |
| 3.1 PRD | [N/A] | FR-7, FR-14, FR-25 đã có ("Cách xem sổ theo Money Manager", "Cách tổ chức và xem Tài khoản tiền theo Money Manager"); không sửa PRD |
| 3.2 Spine kiến trúc | [N/A] | Không đổi AD. AD-28 chỉ nói về lối vào từ ngoài app; `date`, `account` là query trong app như `from`, `to`, `amount` của Story 7.2 (vốn không có trong spine). Ghi rõ ở story, không cần sửa spine |
| 3.3 UX | [!] → [x] | DESIGN.md, EXPERIENCE.md đã sửa (mục 4) |
| 3.4 Khác | [!] | Mockup `mockups/key-book-mobile.html` còn tiêu đề ngày kiểu cũ; spine thắng mockup. Vẽ lại là tuỳ chọn, không chặn story |
| 4 Hướng đi | [x] | Điều chỉnh trực tiếp: thêm một story |

**Ảnh hưởng kỹ thuật (cho Story 4.12):**

- `lib/presentation/book/day_group_header.dart`: viết lại `DayGroupHeader` (cụm trái số ngày, chip, tháng.năm, "Hôm nay", icon; cụm phải tổng ngày), thêm biến thể Tài khoản tiền và tham số `onRecord` (null với người không được ghi). Bỏ `dayGroupMarkerSize`.
- `lib/presentation/accounts/account_detail_screen.dart`: thay `_DayHeading` bằng biến thể của `DayGroupHeader`; đặt "ngữ cảnh ghi" (Tài khoản tiền đang xem) cho [+] và `sidebar-record-button` đọc, ví dụ một provider hoặc `InheritedWidget` theo route.
- `lib/presentation/book/book_screen.dart`: truyền `onRecord` cho mỗi tiêu đề.
- `lib/presentation/record/open_record_form.dart`, `record_form_screen.dart`: tham số tuỳ chọn `date`, `accountId`; cùng nhánh khởi tạo với Mẫu và `transferPrefill` (không mở bản nháp đang giữ); giá trị điền sẵn là giá trị ban đầu.
- `lib/app/router.dart`: `AppRoutes.newTransaction` thêm `date`, `accountId` → query `date`, `account`; đọc query như `_transferPrefillOf`.
- Shell ([+] ở `app_shell.dart`, nút sidebar của Story 4.11): đọc ngữ cảnh ghi.
- ARB `vi`, `en`: tháng.năm (nếu cần chuỗi riêng), "Hôm nay", nhãn hành động "Ghi giao dịch ngày {day}"; chip dùng lại `bookWeekdayShort`.
- Test: `book_screen_test.dart`, `book_calendar_test.dart`, `account_detail_screen_test.dart` (câu đọc của tiêu đề), `record_transfer_prefill_test.dart` (vẫn qua), `layout_stress_test.dart`, `contrast_test.dart` (cặp chip), test design-md mới cho `day-group-header`, test route và test prefill mới; `design_tokens_test.dart` không đổi (84 màu, 13 typography, đã kiểm frontmatter sau khi sửa).
- Golden: `book_day_compact`, `account_detail_compact` chụp lại; thêm `book_day_compact_dark`, `credit_card_detail_compact`, `account_detail_expanded`, một golden chủ đề không mặc định; `book_table_expanded` không đổi.
- `integration_test/app_test.dart`: dòng 4669–4672 tìm `DayGroupHeader` và `header.day` vẫn dùng được; thêm bước chạm tiêu đề và [+] trong S26.

## 4. Thay đổi đã áp dụng (cũ → mới)

### DESIGN.md

**Frontmatter `components.day-group-header`**

- Cũ: `typography` `label-lg`, `color` `on-surface`, `markerColor` `primary`, `subtotalTypography` `label-md`, `subtotalIncome` `income-text`, `subtotalExpense` `expense-text`, `numerals` tabular-nums.
- Mới: `minHeight` 48; `padding` `space-sm space-md` (lề phải = padding của `transaction-row`); `gap` `space-sm`; `dayNumberTypography` `headline-lg`, `dayNumberColor` `on-surface`, `todayDayNumberColor` `primary`; `weekdayChipTypography` `label-sm`, `weekdayChipRadius` `rounded.sm`, `weekdayChipPadding` `space-2xs space-xs`; `weekdayChipBackground`/`Foreground` `surface-container-highest`/`on-surface-variant`; `sundayChipBackground`/`Foreground` `error-container`/`on-error-container`; `saturdayChipBackground`/`Foreground` `primary-fixed`/`on-primary-fixed-variant`; `monthYearTypography` `body-sm`, `monthYearColor` `on-surface-variant`; `todayLabelTypography` `label-md`, `todayLabelColor` `primary`; `subtotalTypography`, `subtotalIncome`, `subtotalExpense` giữ; `subtotalAlign` end; `closingBalanceTypography` `body-sm`, `closingBalanceColor` `on-surface-variant` (S26/S27); `addIcon` `add_circle`, `addIconSize` 20, `addIconColor` `primary`; `hoverBackground`, `pressedBackground` `surface-container-low`; `radius` `rounded.md`; `focus` `focus-ring`; `numerals` giữ. Bỏ `typography`, `color`, `markerColor`.
- Không thêm token màu hay typography.

**Văn bản**

- §Components › Sổ và hàng: `day-group-header` viết lại (cũ: "chấm `primary` + ngày ('Thứ Tư, 25/11/2026 · Hôm nay'); tổng ngày bên phải… Là tiêu đề"). Mới: cụm trái, cụm phải thẳng cột số tiền, chạm để ghi (icon, hover, tiêu điểm, ẩn với Người xem), biến thể S26/S27, quy tắc màn hẹp, ghi chú ngoài phạm vi (gom hàng vào một thẻ).
- §Typography: Headline thêm "số ngày của `day-group-header`"; Label thêm "chip thứ của `day-group-header`".
- §Shapes: `rounded.sm` thêm chip thứ.
- §Do's and Don'ts: thêm một hàng về tiêu đề ngày (token chip, không chỉ dùng màu, không tô chip bằng `income`/`expense`).

### EXPERIENCE.md

- §Inspiration › Money Manager: thêm mục tiêu đề ngày, chạm để ghi, điền sẵn ở chi tiết Tài khoản tiền; "Không chép giao diện" thêm ngoại lệ bố cục tiêu đề ngày (màu và chữ vẫn theo DESIGN).
- §IA › Expanded: nút "+ Ghi giao dịch" điền sẵn Tài khoản tiền ở S26/S27.
- Danh mục bề mặt S11: thêm lối "tiêu đề ngày (Sổ › Ngày, S26, S27)" (mobile) và "tiêu đề ngày ở S26, S27" (desktop).
- §Component Patterns: `sidebar-record-button`, `fab-record` thêm điền sẵn ở S26/S27; hàng `day-group-header` viết lại (cũ: "Sổ › Ngày | Tiêu đề (heading) ngày + Thu/Chi của ngày có dấu; Ghi chú theo ngày ngay dưới").
- §S11: "Mở từ" thêm tiêu đề ngày; hàng Ngày giờ thêm "mở từ tiêu đề ngày: ngày đó + giờ hiện tại"; hàng Bản nháp thêm quy tắc mở có điền sẵn `[Vuong xác nhận 08/12]`; thêm hàng **Điền sẵn theo ngữ cảnh**.
- §Bàn phím trên desktop: thêm hàng "Tiêu đề ngày (S26, S27)".
- §Accessibility › Trình đọc màn hình: thêm mục Tiêu đề ngày; › Tiêu điểm › Sau Lưu S11: thêm "tiêu đề ngày".
- §State › Người xem: thêm "chạm tiêu đề ngày".
- HV-10: bỏ "tiêu đề nhóm ngày" khỏi lối tạo Ghi chú theo ngày `[Vuong xác nhận 08/12]`; sửa bằng cách chạm `day-note-card`.
- HV-15 › S26: Quỹ xem ở S26; tiêu đề ngày biến thể Tài khoản tiền; điền sẵn.
- §Responsive › Expanded: nút sidebar điền sẵn ở S26/S27.

### epics.md

- Sửa UX-DR49 (kiểu mới), UX-DR150 (lối vào S11), UX-DR154 (S15 không mở từ tiêu đề ngày), UX-DR205, UX-DR315 (tiêu điểm về tiêu đề ngày), UX-DR362 (HV-10).
- Thêm **UX-DR425** (kiểu tiêu đề ngày), **UX-DR426** (chạm để ghi, vai trò, trình đọc màn hình), **UX-DR427** (điền sẵn Tài khoản tiền ở S26/S27, route, bản nháp, AD-28), sau UX-DR424 là số lớn nhất.
- Bảng FR: FR-7 và FR-25 thêm Story 4.12. Epic 4 (danh sách epic và phần epic): FRs thêm FR-7, FR-14 và tiêu đề ngày của FR-25; dòng "UX-DR bổ sung" thêm UX-DR49, UX-DR205, UX-DR425–UX-DR427.
- Thêm **Story 4.12: Tiêu đề ngày chạm để ghi và điền sẵn Tài khoản tiền** sau Story 4.11 (12 tiêu chí: kiểu, chip theo thứ, hôm nay và màu Thu/Chi, thẳng cột, biến thể S26/S27, chữ lớn và màn hẹp, chạm → form với ngày, icon và tiêu điểm, trả tiêu điểm và không mở S15, Vai trò, trình đọc màn hình, điền sẵn ở S26/S27 gồm Nguồn của Chuyển khoản, Tài khoản tiền ẩn, Sổ đang lọc, `openRecordForm` và route, AD-28, bản nháp, sáng/tối và chủ đề màu, test design-md và test bị ảnh hưởng, golden, integration_test).
- Story 11.3: lối tạo S15 bỏ "tiêu đề nhóm ngày (Ngày)" `[Vuong xác nhận 08/12]`.

### sprint-status.yaml

- Thêm `4-12-tiêu-đề-ngày-chạm-để-ghi-và-điền-sẵn-tài-khoản-tiền: backlog` sau 4-11; `epic-4: in-progress` và mọi trạng thái khác giữ nguyên.

### Không đổi

PRD, spine kiến trúc (AD-28 giữ nguyên, xem 3.2), mockup (ghi chú ở 3.4).

## 5. Bàn giao

- **Phạm vi:** Minor. Người làm: `bmad-build` hoặc `run_epic.sh 4`, sau Story 4.11 (dùng `sidebar-record-button` và test design-md của Book mà 4.11 thêm).
- **Thành công khi:**
  - Sổ › Ngày, S26, S27: tiêu đề ngày có số ngày lớn, chip thứ (Chủ nhật, Thứ Bảy có tông riêng), tháng.năm, "Hôm nay"; tổng ngày thẳng cột số tiền.
  - Chạm tiêu đề ngày (Thành viên được ghi) mở S11 tab Chi với đúng ngày; Người xem không chạm được.
  - Ở S26/S27, [+], "+ Ghi giao dịch" và tiêu đề ngày điền sẵn Tài khoản tiền (Nguồn khi Chuyển khoản).
  - Sáng/tối và mọi chủ đề màu đạt tương phản; không token mới, không hex.
  - Golden, test design-md, widget test, `layout_stress_test`, integration test qua.
- **Rủi ro:** thấp.
  - Tiêu đề cao hơn (tối thiểu 48, số ngày `headline-lg`) nên mỗi màn Sổ ít hàng hơn một chút. Đây là đổi có chủ đích để dễ liếc như Money Manager.
  - Tiêu đề thành vùng chạm lớn: người dùng có thể chạm nhầm khi cuộn. Ít hại vì ✕ khi chưa đổi gì đóng ngay, không hỏi.

## 6. Danh sách giả định (chờ Vuong xác nhận)

Thiết kế ở mục 2 đã được duyệt nên không đánh dấu. Các điểm dưới đây là chi tiết proposal này tự chọn, đã ghi `[ASSUMPTION]` trong tài liệu:

1. **Vị trí icon `add_circle`:** cuối cụm trái (ngay sau tháng.năm / "Hôm nay"), không phải mép phải. Lý do: thiết kế muốn cả icon ở cuối lẫn tổng ngày thẳng cột số tiền; icon ở mép phải sẽ đẩy cột tổng lệch khỏi cột số tiền.
2. **Tài khoản tiền đã ẩn / Quỹ đã lưu trữ ở S26:** không điền Tài khoản tiền, form mở với mặc định như [+] ở nơi khác, không có thông báo; ngày từ tiêu đề ngày vẫn điền.
3. **Sổ (S13) đang lọc theo Tài khoản tiền:** không điền Tài khoản tiền, chỉ điền ngày khi mở từ tiêu đề ngày.
4. **Bản nháp:** mở có điền sẵn (tiêu đề ngày, Tài khoản tiền) không mở bản nháp đang giữ; bản nháp của form này thay nó, như Mẫu và nút "Trả" hiện nay. Thực tế hiếm gặp vì bản nháp tự mở lại khi app khởi động (`RecordDraftResumer`).
5. **Tên query trong app:** `date=YYYY-MM-DD`, `account=<id>`; giá trị không dùng được bị bỏ qua.
6. **Ghi chú theo ngày (Story 11.3, HV-10):** bỏ lối tạo từ tiêu đề nhóm ngày; còn menu ô Lịch, nút "Tạo" ở Notes, và chạm `day-note-card` để sửa. Có thể thêm lại một hành động phụ (menu nhấn giữ) nếu Vuong muốn.
7. **Câu đọc tiếng Anh:** "Record a transaction on 28/11/2026" (chốt khi viết ARB).
8. **Chi tiết Quỹ:** nếu sau này S29 mở chi tiết Quỹ, đó là S26 và theo cùng quy tắc.

**Ngoài phạm vi, để sau:** gom các hàng Giao dịch của một ngày vào một thẻ có đường chia như Money Manager (hiện mỗi hàng là một thẻ `transaction-row`).
