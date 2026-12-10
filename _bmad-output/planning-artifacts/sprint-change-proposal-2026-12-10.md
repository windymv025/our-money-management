# Sprint Change Proposal — Ghi nhanh ba ô, Sổ rõ hơn ở chế độ tối và màu icon Danh mục

- **Ngày:** 10/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt (Vuong, 10/12/2026: Ghi nhanh phương án A; sửa độ tương phản; cài đặt "Màu icon danh mục" ba kiểu, mặc định Theo danh mục, bảng chín họ màu). Đã áp dụng vào DESIGN.md, EXPERIENCE.md, PRD (FR-25), spine kiến trúc, epics.md, sprint-status.yaml. Còn mở: biểu đồ có theo màu icon không (UX-Q28 / DESIGN O-11).
- **Phân loại:** Minor (thêm Story 4.20 và 4.21 vào cuối Epic 4; một trường mới trên `users/{uid}` và một luật Rules; không đổi AD, không đổi dữ liệu sổ)

## 1. Tóm tắt vấn đề

**Nguồn:** phản hồi của chủ sản phẩm khi dùng bản dev, 10/12/2026. Loại: yêu cầu giao diện từ người dùng.

**Vấn đề 1: Home › "Ghi nhanh" (phương án B của Story 4.11) vẫn đọc thành bộ lọc và trông lệch.** Một nút chính to "+ Ghi khoản chi", hàng dưới là hai nút viền "+ Thu", "⇄ Chuyển khoản" rộng khác nhau.

**Vấn đề 2: Sổ và Home › "Giao dịch gần đây" trông nhoè, nhất là ở chế độ tối.** Bằng chứng:

- Khối ngày gần như trùng nền màn. Đo trên `colorSchemeFor(deepBlue, dark)` ngày 10/12/2026: khối `day-group` dùng `surface-container-lowest` `#0E1117`, nền màn `surface` `#13161C`. Khối **tối hơn** nền, tỷ lệ 1.04. Cả 5 chủ đề miễn phí đều như vậy (1.04–1.05).
- Chữ phụ (Tài khoản tiền • Người tạo • giờ) trông mờ.
- Icon Danh mục là glyph xám trên vòng xám (`on-surface-variant` trên `surface-container-high`), DESIGN O-8 còn mở.
- Vuong lấy Money Manager làm ví dụ tốt: mỗi Danh mục có màu riêng.

**Mockup:** ba file HTML đã chép vào `ux-designs/…/mockups/`:

- `quick-entry-options.html`: phương án A, B, C của Ghi nhanh; chọn A.
- `book-contrast-options.html`: hiện tại và các kiểu A, B, C của icon.
- `category-icon-palette.html`: chín họ màu và sheet cài đặt.

## 2. Quyết định (Vuong, 10/12/2026)

| Chỗ | Quyết định |
|---|---|
| Home › Ghi nhanh | **A: ba ô bằng nhau một hàng** Chi \| Thu \| Chuyển. Mỗi ô có vòng icon 44 trên nhãn. Chi: `remove` trên vòng đặc `expense`, cả ô phủ màu Chi nhạt và có viền màu Chi, nổi nhất. Thu: `add` trên vòng `income` nhạt. Chuyển: `sync_alt` trên vòng `primary` nhạt. Web rộng: ba ô như vậy, icon bên trái nhãn, nhãn đầy đủ "Ghi khoản chi", "Thu", "Chuyển khoản". Chạm mở S11 đúng tab như cũ |
| Độ tương phản (mọi kiểu) | Khối ngày tách rõ khỏi nền màn. Chữ tiêu đề `on-surface` đầy đủ, chữ phụ sáng hơn, tên Danh mục và số tiền đậm ≥ 500, tiêu đề ngày tách rõ |
| Cài đặt mới | Cài đặt › Hiển thị › "Màu icon danh mục", ba kiểu: **A Theo danh mục** (mặc định), **B Theo loại giao dịch**, **C Đơn sắc** |
| Bảng màu A | Chín họ amber, sand, teal, sky, indigo, violet, pink, green, slate, cùng độ sáng. Xanh lá chỉ cho Thu, không có họ đỏ. Vòng là màu họ 12% (sáng) / 16% (tối) trên nền thẻ, lớp phụ duotone cùng màu. Màu theo icon trong catalog; Danh mục không lưu màu |
| Lưu cài đặt | `users/{uid}.category_icon_style` = `by_category` \| `by_kind` \| `mono`, theo Người dùng, đồng bộ giữa các thiết bị của người đó như `theme_scheme`. Giá trị lạ → `by_category`, không xoá |
| Biểu đồ | **Chưa quyết.** Tạm giữ `chart-*` `[ASSUMPTION]`; câu hỏi mở UX-Q28 / DESIGN O-11 |

**Cách hiện thực các sửa chung** (rút từ theme thật, không lấy hex của mockup):

- **Nền khối tối:** khối `day-group` ở chế độ tối dùng `surface-container`, deepBlue `#1F2327`, 1.15:1 so với nền màn; mockup là 1.17. Hàng đang chọn và hover trong khối lên `surface-container-high`. Chế độ sáng không đổi.
- **Chữ phụ:** đã là `on-surface-variant` đầy đủ (deepBlue tối `#C4C6CF`, 9.28:1 trên nền khối mới). Nó trông mờ vì khối tối hơn nền; story cấm giảm độ mờ của màu chữ.
- **Độ đậm:** tên Danh mục `label-lg` và số tiền `currency-body` đã là 600, tức ≥ 500, nên không đổi typography.

**Money Manager parity:** không áp dụng. Ghi nhanh ở Home, bề mặt khối tối và cách tô icon là cách vẽ riêng của OurMoney. Money Manager dùng emoji cho từng Danh mục; OurMoney giữ icon Phosphor và không thêm trường màu cho Danh mục.

## 3. Phân tích ảnh hưởng (checklist)

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story gây ra | [x] | Không phải story lỗi. Do Story 4.11 (Ghi nhanh B), 4.9 (icon Danh mục, O-8) và 4.13 (khối ngày) cộng với nền của `flex_color_scheme` (Story 1.11) |
| 1.2 Loại vấn đề | [x] | Yêu cầu giao diện mới sau khi dùng bản dev |
| 1.3 Bằng chứng | [x] | Mục 1, số đo ở DESIGN › Colors |
| 2.1 Epic hiện tại | [x] | Epic 4 (mọi story done, epic in-progress) nhận Story 4.20, 4.21, như 4.10–4.19. Epic 12–16 đang trong pipeline nên không đụng |
| 2.2–2.5 Epic khác | [x] | Story 12.4 (widget) giữ `quick-record-button`, không đổi. Story 13.1 (màu Thu/Chi tự chọn): ô Ghi nhanh và kiểu "Theo loại" dùng cặp Người dùng chọn khi 13.1 xong. Không epic nào bị bỏ hay đổi thứ tự |
| 3.1 PRD | [!] → [x] | FR-25 thêm một gạch đầu dòng: kiểu màu icon Danh mục theo Người dùng. Không FR mới |
| 3.2 Spine kiến trúc | [!] → [x] | Danh sách dữ liệu của một người dùng, sơ đồ `users/{uid}`, bảng ánh xạ thêm `category_icon_style`. AD không đổi |
| 3.3 UX | [!] → [x] | DESIGN.md, EXPERIENCE.md đã sửa (mục 4) |
| 3.4 Khác | [x] | Ba mockup đã chép. `firestore.rules` và test Rules do Story 4.21 sửa |
| 4 Hướng đi | [x] | Điều chỉnh trực tiếp: thêm hai story |

**Ảnh hưởng tới test khi merge riêng PR tài liệu này: không có test nào trên `main` hỏng.** Đã kiểm 10/12/2026: mọi file test đọc DESIGN.md (`grep design_md.dart`, 21 file) chạy trên worktree từ `origin/main`, kết quả 903 test qua. Lý do:

- Nhóm màu mới nằm ở khoá frontmatter riêng `category-colors`, không nằm trong `colors`. `design_tokens_test` vẫn thấy đúng 42 + 42 màu.
- Bảng tương phản mới nằm ngoài hai bảng của §Độ tương phản. `contrast_test` vẫn thấy 30 / 29 hàng.
- Mọi giá trị cũ mà test đọc đều giữ nguyên: `quick-record-button`, `day-group.background`, `headerDivider`, `transaction-row.leadingIconBackground`. Chỉ thêm khoá mới.

**Test các story phải sửa** (đã ghi trong AC):

- **Story 4.20:**
  - `home_body_test.dart`, `template_row_test.dart`, `record_form_screen_test.dart`, `record_transfer_test.dart`: chỗ tìm nút Ghi nhanh theo chữ hoặc theo `RecordButton`.
  - Test design-md mới cho `quick-entry-tile` và các khoá `*Dark`.
  - Cặp tương phản tối mới.
  - Golden.
- **Story 4.21:**
  - Xoá `transaction-row.leadingIconBackground` / `leadingIconColor` khỏi DESIGN.md.
  - Xoá dòng `expect(row['leadingIconBackground'], …)` trong `day_group_design_md_test.dart`.
  - Test của category picker, form, row, delete-category, settings.
  - Test Rules mới.
  - Golden.

**Ảnh hưởng kỹ thuật:**

- **Story 4.20:**
  - Code: `lib/presentation/home/quick_record.dart` (viết lại thành ba ô), `lib/presentation/book/day_group.dart`, `transaction_row.dart`, `day_group_header.dart` (nền tối).
  - Hằng số mới trong `design_tokens.dart`; ARB.
- **Story 4.21:**
  - `category_icons.dart`: map họ màu.
  - `common/category_icon.dart`: ba kiểu, nhận loại Giao dịch.
  - Mọi nơi gọi `CategoryIcon`.
  - Provider cài đặt cạnh `theme_scheme`; màn Cài đặt; ARB.
  - `firestore.rules` và `test/rules/firestore.test.ts`.

## 4. Thay đổi đã áp dụng (cũ → mới)

### DESIGN.md

**Frontmatter**

- `updated` 2026-12-08 → 2026-12-10.
- Thêm nhóm `category-colors`: 9 màu sáng + 9 `-dark`, mỗi màu có tỷ lệ đo trong chú thích. Nằm ngoài `colors`.
- Thêm component `quick-entry-tile` (Ghi nhanh phương án A) và `category-icon` (ba kiểu, độ mờ vòng 0.12 / 0.16, lớp phụ 0.20, slate cho không icon, Chuyển khoản và Chi-trên-green).
- Các khoá thêm mới:
  - `day-group`: `backgroundDark` `{colors.surface-container}`, `pageSeparationMinDark` 1.12.
  - `transaction-row`: `selectedBackgroundDark` `{colors.surface-container-high}`, `leadingIcon` `{components.category-icon}`.
  - `day-group-header`: `hoverBackgroundDark`, `pressedBackgroundDark`.
- Chú thích mới (giá trị cũ giữ nguyên):
  - `quick-record-button`: từ Story 4.20 chỉ còn là kiểu nút widget.
  - `transaction-row.leadingIconBackground` / `leadingIconColor`: Story 4.21 xoá.

**Văn bản**

- **§Colors › Bề mặt:** thêm câu về nền khối tối (Story 4.20).
- **§Colors › mục mới "Màu icon Danh mục":**
  - Quy tắc ba kiểu.
  - Bảng chín họ có tỷ lệ glyph/vòng và glyph/thẻ, sáng và tối, kèm mức thấp nhất ở 5 chủ đề miễn phí.
  - Tỷ lệ của kiểu "Theo loại".
  - Bảng "Bề mặt thẻ ở chế độ tối".
- **Nền chung › Icon:** glyph Symbols trên vòng có màu dùng weight 400 `[ASSUMPTION]`.
- **`category-icon`:** cũ là "vòng `surface-container-high`, nét `on-surface-variant`, lớp phụ `primary` 0.20 `[ASSUMPTION]`"; mới là ba kiểu theo cài đặt, kèm nơi áp dụng. Ghi rõ Phosphor duotone không có trục weight.
- **Home:** thêm `quick-entry-tile`. `quick-record-button` ghi rõ chỉ còn cho widget.
- **`transaction-row`, `day-group`:** câu về icon màu và nền tối.
- **Shapes `rounded.lg`:** thêm `quick-entry-tile`.
- **Do's and Don'ts:** sửa hàng nút ghi (Home ba ô bằng nhau; vẫn cấm màu Thu/Chi trên nút sidebar, Book, widget). Thêm hàng icon Danh mục.
- **Open items:** O-8 sang "Đã đóng". Thêm O-11 (biểu đồ theo màu icon?) và O-12 (các thẻ khác ở chế độ tối).

### EXPERIENCE.md

- `updated` → 2026-12-10.
- §IA › Home: Ghi nhanh là ba ô `quick-entry-tile`.
- Bảng vị trí I: thêm màu icon Danh mục.
- Nội dung S34 › Hiển thị: thêm "màu icon Danh mục".
- Đoạn mới "Màu icon Danh mục": hàng, sheet ba lựa chọn có xem trước, áp ngay, lưu theo Người dùng, giá trị lạ, Vai trò, trình đọc màn hình.
- Component Patterns:
  - Thêm hàng `quick-entry-tile`.
  - Hàng `quick-record-button` đánh dấu chỉ còn cho widget.
  - `day-group` thêm câu về nền tối.
  - Thêm hàng `category-icon`.
- Accessibility › Không chỉ dùng màu: thêm "Màu icon Danh mục".
- Câu hỏi mở: thêm UX-Q28.
- Sổ giả định: thêm hai dòng (Story 4.20, Story 4.21).

### PRD

- `updated` → 2026-12-10.
- FR-25: thêm gạch đầu dòng về kiểu màu icon Danh mục (theo Người dùng, đồng bộ, mọi Gói; quyết định 10/12/2026; không có trong Money Manager). FR-43 không đổi.

### ARCHITECTURE-SPINE.md

- `updated` → 2026-12-10.
- Danh sách dữ liệu của một người dùng thêm "kiểu màu icon Danh mục".
- Sơ đồ `users/{uid}` thêm `theme_scheme`, `category_icon_style`.
- Bảng ánh xạ thêm hàng "Màu icon Danh mục (FR-25, Story 4.21)": AD-3, AD-6.

### epics.md

- Inventory FR-25: thêm gạch đầu dòng.
- UX-DR sửa: UX-DR28, UX-DR48, UX-DR74, UX-DR124, UX-DR173, UX-DR407, UX-DR422. Mỗi mục thêm đoạn `[Sửa/Thay 10/12/2026]`.
- Thêm **UX-DR450–UX-DR455** (số lớn nhất trước đó là UX-DR449).
- Câu hỏi mở P1: thêm UX-Q28 và dòng các thẻ tối khác.
- Epic List › Epic 4 và đầu Epic 4: thêm Story 4.20, 4.21, các UX-DR mới, component mới.
- FR Coverage Map: FR-12, FR-25.
- **Story 4.20: Ghi nhanh ba ô đều nhau và Sổ rõ hơn ở chế độ tối.** 13 nhóm AC:
  - ba ô compact và expanded, cỡ chữ;
  - tiêu điểm và nhãn đọc, mở form, Vai trò;
  - tương phản ô;
  - nền khối tối, chữ trong khối;
  - test design-md (kể cả test không được sửa);
  - golden;
  - integration_test có `takeScreenshot`.
- **Story 4.21: Màu icon Danh mục theo họ màu và cài đặt kiểu màu.** 14 nhóm AC:
  - map họ màu, token;
  - ba kiểu, nơi áp dụng, biểu đồ giữ nguyên `[ASSUMPTION]`;
  - Cài đặt, lưu và giá trị lạ;
  - Rules và test Rules;
  - test tương phản 9 họ × 3 kiểu × 5 chủ đề × 2 chế độ;
  - test design-md, golden;
  - integration_test có `takeScreenshot` và kiểm tra `users/{uid}` trên Emulator.

### sprint-status.yaml

Chạy lại bằng `bmad-sprint-planning`:

- Thêm `4-20-ghi-nhanh-ba-ô-đều-nhau-và-sổ-rõ-hơn-ở-chế-độ-tối: backlog` và `4-21-màu-icon-danh-mục-theo-họ-màu-và-cài-đặt-kiểu-màu: backlog`.
- 140 mục cũ giữ nguyên trạng thái; `epic-4: in-progress` không đổi.

### Mockup

Đã thêm `mockups/quick-entry-options.html`, `mockups/book-contrast-options.html`, `mockups/category-icon-palette.html`. Ảnh PNG không chép.

## 5. Bàn giao

- **Phạm vi:** Minor.
- **Người làm:** `run_epic.sh 4` (hai story còn lại của Epic 4) hoặc `bmad-build`.
- **Thứ tự:** 4.20 rồi 4.21. Story 4.21 đo tương phản trên nền khối tối của 4.20.
- **Thời điểm:** không chen vào lượt Epic 12–16 đang chạy; chạy sau khi pipeline hiện tại xong.
- **Thành công khi:**
  - Home có ba ô bằng nhau ở mọi cỡ cửa sổ và cỡ chữ; Chi nổi nhất.
  - Ở chế độ tối, khối ngày sáng hơn nền màn (≥ 1.12 ở 5 chủ đề miễn phí).
  - Icon Danh mục có màu theo họ, mặc định; đổi được ba kiểu và đồng bộ giữa các thiết bị.
  - Rules chỉ nhận ba giá trị, có test.
  - Mọi cặp glyph/vòng ≥ 3:1.
  - Golden và integration_test (có ảnh chụp) qua.
- **Rủi ro:** thấp.
  - Ô Ghi nhanh có màu Thu/Chi, ngược quy tắc của Story 4.11. Đây là quyết định của Vuong, chỉ áp cho Home; widget, sidebar, Book vẫn theo quy tắc cũ.
  - Icon có màu mà biểu đồ vẫn theo `chart-*` có thể làm cùng một Danh mục mang hai màu (UX-Q28).

## 6. Giả định chưa được Vuong xác nhận

1. Biểu đồ Báo cáo giữ `chart-*`, không theo màu icon (UX-Q28, DESIGN O-11). Vuong chưa quyết.
2. Chỉ khối `day-group` đổi nền ở chế độ tối. Period card, `account-card`, `template-chip`, `summary-strip` chưa đổi (DESIGN O-12).
3. Không thêm đường kẻ dưới tiêu đề ngày. Tiêu đề tách rõ nhờ khối sáng hơn nền và chữ đầy đủ.
4. Glyph Symbols trên vòng có màu dùng weight 400 (ô Ghi nhanh, glyph Chuyển khoản trong icon Danh mục).
5. Nhãn tiếng Anh của ô compact: "Expense", "Income", "Transfer".
6. Glyph Chi của ô Ghi nhanh dùng `surface-container-lowest`, sáng ở chế độ sáng và tối ở chế độ tối. Đo deepBlue 3.58 / 7.02.
7. Kiểu "Theo loại" dùng tông chữ `expense-text` / `income-text` cho glyph, vì `income` sáng chỉ đạt 2.22:1 trên vòng nhạt.
8. Họ màu theo nhóm picker, với ngoại lệ: `baby` → indigo, `receipt` → teal, `sparkle` và `scissors` → pink. Danh mục Chi có icon họ green vẽ slate.
9. Rules chỉ nhận ba giá trị `by_category`, `by_kind`, `mono`. Khác `theme_scheme`, vốn nhận mọi chuỗi 1–32 ký tự.
10. Độ sáng OKLCH của chín họ chênh không quá 0.06 trong mỗi chế độ (đo: 0.49–0.54 sáng, 0.76–0.81 tối).
11. Ngưỡng tách bề mặt khối/nền tối là ≥ 1.12. Đây không phải cặp WCAG; lấy theo mockup (1.17) và mức thấp nhất đo được (sakura 1.13).
