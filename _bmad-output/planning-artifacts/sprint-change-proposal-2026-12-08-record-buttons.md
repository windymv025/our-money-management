# Sprint Change Proposal — Nút ghi rõ ràng ở Home và trên desktop

- **Ngày:** 08/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt (Vuong, 08/12/2026: Home phương án B, desktop phương án D, màu nút theo bộ màu của chủ đề); đã áp dụng vào DESIGN.md, EXPERIENCE.md, epics.md, sprint-status.yaml
- **Phân loại:** Minor (thêm Story 4.11 vào Epic 4; chỉ đổi giao diện và lối vào form ghi trên desktop; không đổi FR, AD hay dữ liệu)

## 1. Tóm tắt vấn đề

**Nguồn:** phản hồi của chủ sản phẩm khi dùng bản dev, 08/12/2026. Loại: yêu cầu giao diện từ người dùng, kèm một phần đặc tả đã có nhưng chưa được dựng.

**Vấn đề 1: Home › "Ghi nhanh" trông như bộ lọc, không giống nút thêm Giao dịch.** Bằng chứng (`lib/presentation/home/quick_record.dart`, DESIGN `quick-record-button` cũ):

- Ba ô bằng nhau (`Expanded`) nằm trong một khung gradient chung `surface-container-low` → `surface-container-high`: dáng một segmented control.
- Nhãn là danh từ "Chi", "Thu", "Chuyển khoản", không có động từ hay dấu cộng.
- Icon `arrow_upward` / `arrow_downward` đọc thành "sắp xếp tăng/giảm".
- Khi có tiêu điểm bàn phím, ô có nền xám và viền đậm, trông như "đang chọn".
- Trên màn rộng mỗi ô kéo giãn khoảng 400px, thành một thanh tab.

**Vấn đề 2: web máy tính (expanded, ≥ 840) không có nút ghi.** Bằng chứng (`lib/presentation/shell/app_shell.dart`, `lib/presentation/book/book_screen.dart`):

- Expanded không có bottom-nav nên không có [+].
- Nút đầu trang Book "Chuyển khoản · Giao dịch mới" mà UX-DR150, UX-DR244, EXPERIENCE §S11 và §Bàn phím trên desktop yêu cầu chưa được dựng; Book chỉ có "Xuất" trong menu ⋮.
- Lối ghi duy nhất trên desktop là "Ghi nhanh" ở Home; ở Book, Báo cáo, Tài khoản tiền… người dùng phải quay về Home.

## 2. Phương án đã cân nhắc và quyết định

| Chỗ | Phương án | Kết luận |
|---|---|---|
| Home | A: giữ ba ô, chỉ bỏ gradient và đổi icon | Không chọn: vẫn dáng bộ chọn ba ô bằng nhau |
| Home | **B: một nút chính "+ Ghi khoản chi" + hai nút phụ có viền "+ Thu", "⇄ Chuyển khoản", rộng theo nhãn** | **Chọn** (Vuong). Chi là việc làm nhiều nhất nên là nút chính |
| Desktop | Chỉ dựng nút đầu trang Book như đặc tả cũ | Không đủ: các màn khác vẫn không có lối ghi |
| Desktop | **D: nút "+ Ghi giao dịch" cố định đầu `sidebar-nav` (như nút Soạn thư của Gmail) ở mọi màn, cộng nút đầu trang Book "Chuyển khoản" (phụ) và "+ Giao dịch mới" (chính) như đã đặc tả** | **Chọn** (Vuong) |

**Màu nút** (lời Vuong: "màu nút phải theo bộ màu của theme"): nút chính `{colors.primary}` / `{colors.on-primary}`, nút phụ không nền, viền `{colors.outline}`, chữ `{colors.primary}`. Các màu này đến từ `ColorScheme` của chủ đề đang chọn (Story 1.11), nên đổi theo chủ đề và theo sáng/tối. Không dùng `income`, `expense`, `income-text`, `expense-text`, `transfer` cho nền, viền, chữ hay icon của nút. Không mã hex viết thẳng. Không thêm token màu mới.

**Icon có mang màu loại không:** không. Icon nhỏ cũng theo màu chữ của nút. Lý do: nhãn đã nói rõ loại; icon màu Thu/Chi trên nền `primary` có thể không đạt tương phản ở mọi chủ đề, và làm nút trông như con số Thu/Chi.

**Money Manager parity:** không áp dụng. Home "Ghi nhanh" và khung desktop (sidebar, đầu trang Book bản web) là phần riêng của OurMoney (Money Manager Android không có hai bề mặt này), theo quy tắc ở AGENTS.md. Widget S38 giữ đúng tập tính năng của FR-22 (theo Money Manager); chỉ kiểu vẽ nút đổi theo hệ thiết kế OurMoney.

## 3. Phân tích ảnh hưởng (checklist)

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story gây ra | [x] | Không phải một story lỗi; phát hiện khi dùng bản dev sau Epic 3 (Home, S11) và Story 1.4 (khung expanded) |
| 1.2 Loại vấn đề | [x] | Yêu cầu giao diện mới + đặc tả chưa dựng (nút đầu trang Book) |
| 1.3 Bằng chứng | [x] | Mục 1 |
| 2.1 Epic hiện tại | [x] | Epic 4 (in-progress) nhận thêm Story 4.11, như Story 4.10 |
| 2.2–2.5 Epic khác | [x] | Epic 11 Story 11.5: thứ tự Tab trong sidebar thêm nút mới, nút đầu trang Book do Story 4.11 dựng, phím `N` giữ ở 11.5. Epic 12 Story 12.4: kiểu nút widget theo `quick-record-button` mới. Story 12.6: không đổi (nút thông báo do hệ thống vẽ). Không epic nào bị bỏ hay đổi thứ tự |
| 3.1 PRD | [N/A] | FR-5, FR-22, FR-25 không đổi; PRD không mô tả hình dạng nút |
| 3.2 Spine kiến trúc | [N/A] | Không đổi AD; vẫn đi qua `openRecordForm` và điều kiện "được ghi" có sẵn |
| 3.3 UX | [!] → [x] | DESIGN.md, EXPERIENCE.md đã sửa (mục 4) |
| 3.4 Khác | [!] → [x] | Mockup `key-home-mobile.html` và `key-book-desktop.html` đã vẽ lại theo các nút mới (08/12/2026) |
| 4 Hướng đi | [x] | Điều chỉnh trực tiếp: thêm một story |

**Ảnh hưởng kỹ thuật (cho Story 4.11):**

- `lib/presentation/home/quick_record.dart`: bỏ `QuickRecordPanel` dạng khung gradient, viết lại `QuickRecordButton` thành nút chính / nút phụ; hằng số `quickRecordIconSize` 18 và typography `label-md` đổi.
- `lib/presentation/shell/app_sidebar_nav.dart`, `app_shell.dart`: thêm nút "+ Ghi giao dịch", dùng cùng điều kiện `canRecord` với [+] và `FocusNode` để trả tiêu điểm.
- `lib/presentation/book/book_screen.dart`: thêm hai nút đầu trang ở expanded.
- ARB `vi`, `en`: nhãn hiện và nhãn đọc mới.
- Test đụng tới: `home_body_test.dart`, `template_row_test.dart`, `record_form_screen_test.dart`, `record_transfer_test.dart` (dùng `QuickRecordPanel`, `QuickRecordButton`, `quickRecordIconSize`), `shell_design_md_test.dart` (thêm `sidebar-record-button`; test `sidebar-nav`, `fab-record` hiện có không đổi giá trị), test design-md mới cho `quick-record-button`, `button-secondary`, `book-header-actions`; `layout_stress_test.dart`; golden `home_templates_compact`, `home_offline_compact`, `shell_compact`, `shell_expanded`, `book_table_expanded` (Windows trong story, Linux ở QA của epic).
- `integration_test/app_test.dart` dùng key `quick-record-expense|income|transfer`: giữ nguyên key; thêm bước cho sidebar và đầu trang Book.
- Test hiện có đọc frontmatter DESIGN.md (`design_tokens_test.dart`: 42 màu sáng + 42 tối, 13 typography; các `*_design_md_test.dart`): không thêm màu hay typography nên các test này vẫn qua; chỉ khối `quick-record-button` đổi khoá, và hiện chưa test nào đọc khối đó.

## 4. Thay đổi đã áp dụng (cũ → mới)

### DESIGN.md

**Frontmatter `components`**

- `quick-record-button`
  - Cũ: `background` `surface-container-lowest`, `foreground` `on-surface`, `label-md`, radius `DEFAULT`, `iconSize` 18, `panelBackground` gradient `surface-container-low` → `surface-container-high`, `panelRadius` `md`.
  - Mới: `order` expense, income, transfer; `layout` một hàng nếu vừa, không vừa thì nút chính dòng 1, hai nút phụ dòng 2; `alignment` start; `width` theo nhãn; `gap` `space-sm`; `label-lg`; radius `lg`; minHeight 48; padding `0 space-md`; `iconSize` 20; `iconColor` theo màu chữ của nút; icon `add` / `add` / `swap_horiz`; `primaryBackground` `primary`, `primaryForeground` `on-primary`, `primaryShadow` `level-0`; `secondaryStyle` `{components.button-secondary}`; `focus` `focus-ring`; `focusBackground` none.
- Thêm `button-secondary`: nền transparent, chữ `primary`, viền 1px `outline`, `label-lg`, radius `lg`, minHeight 48, padding `0 space-md`, `disabledForeground` `on-surface-variant`, `focus` `focus-ring`.
- Thêm `sidebar-record-button`: nền `primary`, chữ `on-primary`, `label-lg`, radius `lg`, minHeight 56, padding `0 space-lg`, margin `space-sm space-md`, rộng theo nhãn, icon `add` 24, shadow `level-0`, `focus` `focus-ring`.
- Thêm `book-header-actions`: `transferStyle` `button-secondary` + icon `swap_horiz`; "Giao dịch mới" nền `primary`, chữ `on-primary`, icon `add`, shadow `level-0`; `label-lg`, radius `lg`, minHeight 48, gap `space-sm`.
- `widget.buttonStyle` vẫn trỏ `{components.quick-record-button}` (nay là kiểu mới).
- `updated` 2026-11-25 → 2026-12-08.

**Văn bản**

- §Components › Nền chung: `button-primary` "tối đa một nút chính mỗi màn" → "tối đa một nút chính trong vùng nội dung của mỗi màn; `sidebar-record-button` thuộc khung điều hướng nên không tính" `[Vuong xác nhận 08/12]`. Thêm mục `button-secondary`.
- §Components › Khung điều hướng: `sidebar-nav` thêm nút ghi dưới household-switcher; thêm mục `sidebar-record-button`.
- §Components › Form ghi: `record-form-panel` nêu rõ hộp thoại 560 khi mở từ màn không phải Book (kể cả từ sidebar); thêm mục `book-header-actions`.
- §Components › Home: `quick-record-button` viết lại theo phương án B (cũ: "ba nút … trong khung gradient nhẹ …; icon theo màu loại, Chuyển khoản trung tính").
- `widget`: cũ "nút theo kiểu quick-record-button" → mới: Chi nút chính, Thu và Chuyển khoản nút phụ, màu theo chủ đề app ghi vào kho widget, không màu Thu/Chi `[Vuong xác nhận 08/12]`; 4×1 có thể rút nhãn `[Vuong xác nhận 08/12]`.
- "Lối tắt ghi nhanh ngoài app" (S44, S45, S46): thêm câu "không theo `quick-record-button`: hệ thống vẽ nút, app không đặt màu".
- §Shapes: `rounded.lg` thêm nút phụ và các nút ghi.
- §Do's and Don'ts: thêm một hàng về nút ghi (nút thật, rộng theo nhãn; không dáng bộ lọc, không màu Thu/Chi, desktop luôn có lối ghi).

### EXPERIENCE.md

- `updated` → 2026-12-08.
- §IA › Expanded: thứ tự sidebar thêm "+ Ghi giao dịch" sau household-switcher; thêm một dòng: nút này thay [+] trên desktop, mở `record-form-panel` tab Chi, ẩn với Người xem và Người ghi tạm khoá.
- §IA › Home: cũ "nút ghi nhanh Chi / Thu / Chuyển khoản nội bộ" → mới "nút ghi nhanh: một nút chính '+ Ghi khoản chi' và hai nút phụ có viền '+ Thu', '⇄ Chuyển khoản', rộng theo nhãn, căn trái". Heading "Ghi nhanh" giữ nguyên.
- Danh mục bề mặt S11, cột desktop: cũ "từ 'Giao dịch mới' / 'Chuyển khoản'" → mới "từ '+ Ghi giao dịch' trên sidebar (mọi màn), nút ghi nhanh ở Home, 'Giao dịch mới' / 'Chuyển khoản' ở đầu trang Book".
- §Component Patterns: `sidebar-nav` nhắc nút mới; thêm hàng `sidebar-record-button` và `book-header-actions`; hàng `quick-record-button` viết lại (nhãn đọc, không có trạng thái chọn, chỉ `focus-ring`, ẩn với Người xem và Người ghi tạm khoá).
- §S11 điểm mở: thêm hai lối vào desktop.
- §Bàn phím trên desktop › Bố cục: thêm thứ tự Tab trong sidebar; nút đầu trang Book trỏ `book-header-actions`.
- §Accessibility › Tiêu điểm › Sau Lưu S11: thêm "+ Ghi giao dịch" và "Chuyển khoản"; Book desktop luôn vào hàng vừa thêm (kể cả mở từ sidebar); đóng không lưu → về nút đã mở.
- §State › Người xem: thêm các nút ghi desktop vào danh sách bị ẩn.
- HV-14 (widget S38): thêm hàng "Nút" theo `quick-record-button` mới, màu theo chủ đề, không màu Thu/Chi `[Vuong xác nhận 08/12]`.
- HV-23 › S44: thêm "nút do hệ thống vẽ (chỉ chữ), không theo `quick-record-button`; app không đặt màu".
- §Responsive › Expanded: thêm "có nút '+ Ghi giao dịch' thay [+]".

### epics.md

- Sửa UX-DR46 (sidebar có nút ghi), UX-DR74 (quick-record-button kiểu mới), UX-DR87 (widget), UX-DR123 (thứ tự sidebar), UX-DR124 (Home), UX-DR150 (lối vào desktop), UX-DR183, UX-DR194, UX-DR244 (thứ tự Tab sidebar, `book-header-actions`), UX-DR315 (tiêu điểm sau Lưu và sau đóng).
- Thêm **UX-DR421** (`button-secondary`), **UX-DR422** (Home phương án B), **UX-DR423** (`sidebar-record-button`, phương án D), **UX-DR424** (`book-header-actions`), sau UX-DR420 là số lớn nhất.
- Epic 4: dòng "UX-DR bổ sung" thêm UX-DR74, UX-DR194, UX-DR315, UX-DR421–UX-DR424; thêm **Story 4.11: Nút ghi rõ ràng ở Home và trên desktop** (12 tiêu chí: Home B, xuống dòng và cỡ chữ, tiêu điểm và nhãn đọc, trả tiêu điểm, nút sidebar, mở form từ sidebar, nút đầu trang Book, Vai trò, sáng/tối và chủ đề màu, test design-md, golden, integration_test).
- Story 11.5: thứ tự Tab thêm sidebar; ghi chú nút đầu trang Book đã có từ Story 4.11.
- Story 12.4: thêm một dòng **And** về kiểu nút widget (UX-DR87, UX-DR422).
- Story 12.6: không đổi (đã nói nút do hệ thống vẽ, chỉ chữ).

### sprint-status.yaml

- Thêm `4-11-nút-ghi-rõ-ràng-ở-home-và-trên-desktop: backlog` sau 4-10; `epic-4: in-progress` và mọi trạng thái khác giữ nguyên.

### Không đổi

PRD, spine kiến trúc. Mockup `key-home-mobile.html` và `key-book-desktop.html` đã cập nhật theo các nút mới (08/12/2026).

## 5. Bàn giao

- **Phạm vi:** Minor. Người làm: `bmad-build` hoặc `run_epic.sh 4` (Story 4.11 là story duy nhất còn lại của Epic 4).
- **Thành công khi:**
  - Home: ba nút theo UX-DR422, không còn khung gradient hay mũi tên ↑/↓; trông và đọc là nút thêm Giao dịch ở cả compact lẫn expanded.
  - Desktop: "+ Ghi giao dịch" có ở mọi màn cho Thành viên được ghi; Book có "Chuyển khoản" và "+ Giao dịch mới".
  - Màu nút đổi theo chủ đề màu và sáng/tối; không màu Thu/Chi, không hex viết thẳng.
  - Người xem, Người ghi tạm khoá không thấy nút ghi nào.
  - Golden cập nhật; test design-md mới qua; widget test, `layout_stress_test` và integration test qua.
- **Rủi ro:** thấp.
  - Ở 390px ba nút không vừa một hàng nên Home cao thêm khoảng một hàng nút (48 + 8). Đã chọn bố cục hai dòng có thứ tự rõ `[Vuong xác nhận 08/12]`; nếu Vuong thấy chiếm chỗ, phương án dự phòng là rút nhãn nút chính còn "+ Chi" ở compact.
  - Trên Book desktop có hai nút chính (sidebar và đầu trang) cùng mở tab Chi. Đây là trùng có chủ ý theo quyết định D; DESIGN coi nút sidebar thuộc khung `[Vuong xác nhận 08/12]`.

## 6. Danh sách giả định — Vuong đã xác nhận tất cả (08/12/2026)

Vuong đồng ý toàn bộ 10 giả định dưới đây; trong các tài liệu, dấu `[ASSUMPTION]` của chúng đã đổi thành `[Vuong xác nhận 08/12]`.

1. Compact: khi ba nút không vừa một hàng, nút chính ở dòng 1, hai nút phụ ở dòng 2 (không dàn tự do kiểu Wrap).
2. Nhãn đọc: "Ghi khoản chi", "Ghi khoản thu", "Ghi Chuyển khoản" (chứa chữ hiện trên nút, đạt WCAG 2.5.3).
3. Bản tiếng Anh: nhãn hiện "Add expense", "Income", "Transfer"; nhãn đọc "Add expense", "Add income", "Add transfer"; sidebar "Record transaction" (chốt khi viết ARB).
4. Icon nút không mang màu loại; theo màu chữ của nút (quyết định trong proposal này, Vuong cho phép tự chọn).
5. Nút ghi không có bóng (`level-0`), kể cả nút chính và nút sidebar; khác `button-primary` mặc định (`level-2`) vì đây là nút nằm trong nội dung, không phải nút nổi.
6. `sidebar-record-button` cao 56, rộng theo nhãn, nằm dưới household-switcher (giữ UX-DR123: switcher ở đầu).
7. `sidebar-record-button` thuộc khung điều hướng, không tính vào giới hạn "một nút chính mỗi màn".
8. Widget S38: nút theo kiểu mới với màu chủ đề do app ghi vào kho widget; 4×1 có thể rút nhãn.
9. Integration test đổi cỡ cửa sổ sang expanded bằng `tester.view.physicalSize`.
10. Vẫn giữ heading "Ghi nhanh" và key `quick-record-*`.

**Ghi chú ngoài phạm vi:** epics.md đang có hai mục cùng số UX-DR416 ("Ô nhập viền làm nhẹ" và "S44 Thông báo ghi nhanh"), và không có UX-DR414. Proposal này không đánh số lại để không làm lệch các tham chiếu đã có; nên sửa riêng.
