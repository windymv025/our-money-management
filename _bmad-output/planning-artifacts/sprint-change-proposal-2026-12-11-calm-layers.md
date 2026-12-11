# Sprint Change Proposal — Giao diện "Calm Layers" (Epic 19)

- **Ngày:** 11/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch (bmad-correct-course). Chỉ các quyết định Vuong đã chốt ngày 11/12/2026 được coi là đã duyệt; mọi điều còn lại mang `[ASSUMPTION]` và nằm ở §7.
- **Trạng thái:** đã duyệt hướng đi và mockup (Vuong, 11/12/2026); các giả định ở §7 chờ Vuong xác nhận.
- **Phân loại:** Moderate — thêm Epic 19 (5 story) vào backlog; đổi token DESIGN.md (bề mặt, chữ, typography, bo góc, bóng, component); không đổi PRD, không đổi spine, không đổi dữ liệu hay hành vi.
- **Mockup đã duyệt:** [ux-designs/ux-our-money-management-2026-11-24/mockups/calm-layers.html](ux-designs/ux-our-money-management-2026-11-24/mockups/calm-layers.html) (+ thư mục `calm-layers/` ảnh "trước").

## 1. Tóm tắt vấn đề

**Nguồn:** Vuong xem lại app (Cài đặt, Cài đặt Hộ, Chi tiết Giao dịch, Tài khoản, Báo cáo, Sổ; web và Android) ngày 11/12/2026, cùng ảnh chụp từ test tự động. Loại: yêu cầu giao diện từ chủ sản phẩm.

Vấn đề Vuong nêu: chỗ có thẻ nâng nội dung lên, chỗ nội dung chìm vào nền; nút trông giống ô nhập; chữ tương phản quá yếu. Bản rà soát trong mockup (mục 1) ghi bằng chứng:

- Nền màn `#F6F7FB` và thẻ `#FCFCFD` chỉ chênh ~1.03:1, bóng 4–5%: thẻ có mà gần như không thấy.
- Trang chủ, Sổ, Tài khoản tiền có thẻ; Cài đặt, Cài đặt Hộ, hub, Chi tiết Giao dịch, Danh mục, Ngân sách, Báo cáo thì chữ nằm thẳng trên nền.
- "Thêm Tiền tệ phụ", "Tạo Mẫu", "Gắn Trả góp", "Rời Hộ", "Xoá Hộ" là nút chỉ có viền, cùng độ dày và bo góc với ô nhập; nút Lưu tắt có nền xám như ô trống.
- Chi tiết Giao dịch chỉ là danh sách nhãn/giá trị, Sửa và Xoá là icon nhỏ trên thanh đầu.
- Năm kiểu bộ chọn khác nhau; chip cam Chi/Thu ở Danh mục lệch hẳn màu chủ đề.
- Tiêu đề nhóm màu primary nhỏ trông như link; chữ phụ ~4.2:1 (Vuong không nhận).
- Ở màn Thành viên & Lời mời, hai nút nguy hiểm nằm sát nút chính.

Mong muốn: tối giản, sạch, "cao cấp"; nhóm nội dung tách thành thẻ, nút tách khỏi nền, ô nhập ra ô nhập, thông tin quan trọng nổi bật, quét nhanh và dùng theo thói quen.

## 2. Quyết định (Vuong, 11/12/2026)

1. **Ba tầng duy nhất:** nền màn → thẻ trắng chứa **mọi** nhóm nội dung (inset grouped list: tiêu đề nhóm nhỏ đậm **ngoài** thẻ, hàng trong thẻ cách nhau bằng đường mảnh thụt) → ô nhập lõm trong thẻ (nền xám, không viền; đang nhập: nền trắng + viền primary + quầng mềm). Áp cho Cài đặt và mọi màn con, hub, Cài đặt Hộ, Chi tiết Giao dịch, Danh mục, Ngân sách, Báo cáo, Tài khoản, Thành viên.
2. **Nền "như iOS/Samsung" (phương án C / 2):** sáng nền `#F2F2F5`, thẻ `#FFFFFF`, ô nhập `#F2F2F5`, đường kẻ `#E9E9EE`; tối nền `#111214`, thẻ `#1C1D21`, ô nhập `#26282D`, đường kẻ `#2B2D33`. Tối tách tầng bằng tông, không bóng. Thẻ sáng: viền 1px rgba(17,24,39,.06) + bóng `0 1px 2px rgba(17,24,39,.05), 0 6px 18px rgba(17,24,39,.05)`.
3. **Chữ:** chính `#141A24`, phụ `#3C3C44`, meta `#5C5C66`, tiêu đề nhóm `#3A3A42` đậm 700; tối `#EEF1F5`, `#C4CCD7`, `#A7B0BE`, `#C9D1DC`. Mọi cặp chữ ≥ 5.5:1 trên bề mặt thật.
4. **Nút và ô nhập:** nút chính đặc + bóng; nút phụ **tonal** (primary ~10%, chữ primary, không viền); nút nguy hiểm tonal hồng `#FCE8EC` chữ `#B4234A`; nút chữ cho mức thấp. Bỏ nút chỉ có viền. Hành động phá huỷ ở nhóm "Vùng nguy hiểm" / vị trí riêng, không sát nút chính.
5. **Một con số chính mỗi màn;** dấu ấn là thẻ hero navy (gradient từ primary của chủ đề, chữ trắng, viền mảnh champagne `#C8A96A` ~45%, thanh tiến độ champagne) ở Period card Home, Tài khoản tiền / tài sản ròng, đầu Chi tiết Giao dịch.
6. **Một kiểu segmented control** (rãnh xám, núm trắng nổi) cho mọi bộ chọn chế độ; tab gạch chân chỉ cho tab cấp trang (Báo cáo · Xu hướng · Ngân sách). Chi tiết Giao dịch: hero header + nhóm "Thông tin" + thanh đáy "Xoá" (tonal nguy hiểm) và "Sửa Giao dịch" (chính).
7. **Chủ đề màu:** giữ bộ chọn, 5 miễn phí + 6 Premium, mặc định deepBlue, theo Người dùng. Mới: chủ đề **chỉ đổi màu nhấn**; mọi bề mặt cố định (blendLevel 0 + ghi đè). Mọi chủ đề giữ primary ≥ 4.5:1 trên thẻ trắng và trên `#1C1D21`. Chấm thứ ba của ô xem trước thành hero tí hon. Bỏ cách vá tối của Story 4.20.
8. **Font Inter** cho mọi vai trò (thay Plus Jakarta Sans); đóng gói asset; chữ số bằng chiều rộng cho mọi số tiền; 400/500/600/700/800; body 15, meta 12.5–13/500, tiêu đề nhóm 13/700, số hero 34/800 −0.02em; kiểm lại chiều cao dòng có dấu tiếng Việt.
9. **Không đổi:** màu ngữ nghĩa (income*, expense*, transfer, pending*, error*, chart-*, category-colors), mọi hành vi, dữ liệu, tính năng PRD. Chỉ thị giác.

## 3. Phân tích ảnh hưởng (checklist bmad-correct-course)

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1. Hiểu trigger và bối cảnh | [x] | Phản hồi trực tiếp của chủ sản phẩm + ảnh test thật; mockup đã duyệt |
| 2.1 Epic hiện tại (14, đang chạy) | [N/A] | Epic 14 đang chạy không bị đổi; màn của nó (S41 Kết nối AI, hộp đề xuất) được vẽ lại ở 19.3–19.4 sau khi Epic 14 xong |
| 2.2 Epic đã xong (1, 4, 13…) | [x] | Story 1.3, 1.11, 4.13, 4.18, 4.19, 4.20, 4.21 đã làm theo token cũ; Epic 19 vẽ lại, không mở lại story cũ |
| 2.3 Epic tương lai | [!] | Epic 15–18 và Story 9.5 (trong các PR đang mở) sẽ vẽ màn mới; sau khi Epic 19.2 xong, màn mới phải dùng thành phần Calm Layers (xem §6) |
| 2.4 Epic mới | [x] | Epic 19 "Giao diện Calm Layers", 5 story; số 19 vì 15–18 đã có chủ |
| 2.5 Thứ tự | [x] | 19.1 → 19.2 → 19.3 → 19.4 → 19.5; 19.1 phải đi trước, và đi **cùng** PR token |
| 3.1 PRD | [N/A] | Không đổi FR/NFR; FR-25 (hiển thị) và NFR-11 vẫn đúng |
| 3.2 Architecture spine | [N/A] | Không AD mới; chỉ `lib/presentation/` và `assets/fonts/`; quy tắc Ports & Adapters, `Icons.*`, `color_literal_scan` giữ |
| 3.3 UX (DESIGN, EXPERIENCE) | [x] | DESIGN.md đổi nhiều (frontmatter + thân); EXPERIENCE.md đổi vị trí nút S12/S21/S34 và thêm hành vi các thành phần mới |
| 3.4 Artifact khác (test, CI) | [!] | Test Flutter đọc frontmatter DESIGN.md và so với theme app; PR chỉ có tài liệu bỏ qua CI → xem §6 cảnh báo thứ tự merge |
| 4. Hướng đi | [x] | Direct Adjustment: thêm epic mới, không rollback, không giảm MVP |
| 5. Đề xuất | [x] | Tài liệu này |
| 6. Duyệt và bàn giao | [x] | Hướng đi đã duyệt; giả định §7 chờ xác nhận |

**Ảnh hưởng kỹ thuật:** `lib/presentation/theme/` (token, `color_themes.dart` blendLevel 0 + ghi đè bề mặt, typography Inter, elevation, rounded), widget dùng chung mới, ~36 chỗ `OutlinedButton`, mọi màn có bố cục nhóm; ~86 golden mỗi nền tảng (Windows + Linux) chụp lại; `design_tokens_test`, `contrast_test`, các `*_design_md_test`. Không chạm `domain/`, `data/`, Rules, Functions, dữ liệu.

## 4. Hướng đi đề xuất

**Direct Adjustment** — thêm Epic 19 sau các epic đang có, chạy batch (`run_epic.sh 19 --batch`) như các epic UI trước. Không rollback (giao diện cũ vẫn dùng được tới khi 19.x lên). Không đổi MVP.

- **Công sức:** trung bình–lớn (5 story; 19.1 và 19.2 là nền, 19.3–19.5 là áp vào màn). Phần lớn là thay widget và chụp lại golden.
- **Rủi ro:** (a) CI đỏ nếu token DESIGN.md lên `main` trước Story 19.1 (§6); (b) golden đổi gần hết, review dựa vào GIF và ảnh so sánh; (c) độ dày chữ Inter với dấu tiếng Việt — kiểm bằng golden 200%; (d) xung đột với PR Epic 15–18 đang mở (chúng vẽ màn mới theo token cũ).
- **Thời gian:** không ảnh hưởng ngày phát hành P1 nếu chạy sau Epic 14; nên làm trước khi các màn của Epic 15–18 được build để tránh vẽ hai lần.

## 5. Thay đổi đã áp dụng (cũ → mới)

### DESIGN.md (`ux-designs/ux-our-money-management-2026-11-24/DESIGN.md`)

| Phần | Cũ | Mới |
|---|---|---|
| `updated`, `description` | 2026-12-10; Stitch roundness 8 | 2026-12-11; Calm Layers, Inter, chủ đề chỉ đổi màu nhấn |
| `colors` (light) | 42 key; bề mặt/brand là chủ đề A (`surface #FAF8FF`, `primary #0F766E`…), giá trị tham chiếu | 47 key. Bề mặt, chữ, đường viền **cố định**: `surface #F2F2F5`, `surface-container-lowest #FFFFFF`, `-low #F2F2F5`, `surface-container #EBEBF0`, `-high #E4E4EA`, `-highest #DCDCE3`, `on-surface #141A24`, `on-surface-variant #3C3C44`, `outline #75757F`, `outline-variant #E9E9EE`, `outline-field #8A8A94`, `inverse-surface #2C2D33`, `inverse-on-surface #F2F2F5`. Key mới: `on-surface-muted #5C5C66`, `group-title #3A3A42`, `danger-tonal #FCE8EC`, `on-danger-tonal #AD2045`, `hero-accent #C8A96A`. Key nhấn = deepBlue đo từ flex 9.0.0: `primary #3F5F90`, `primary-container #D6E3FF`, `on-primary-container #254777`, `primary-fixed #D6E3FF`, `on-primary-fixed-variant #254777`. Màu ngữ nghĩa không đổi |
| `colors` (dark) | 42 key "deep mossy slate" | 47 key "charcoal": `surface #111214`, `lowest #1C1D21`, `low #26282D`, `container #2A2C31`, `high #303238`, `highest #3A3C43`, `on-surface #EEF1F5`, `on-surface-variant #C4CCD7`, `on-surface-muted #A7B0BE`, `group-title #C9D1DC`, `outline #8E9099`, `outline-variant #2B2D33`, `outline-field #73767F`, `danger-tonal #3A1C25` / `#FDA4AF`, `inverse #E4E5EA` / `#1C1D21`; nhấn deepBlue `primary #A8C8FF`, `on-primary #07305F`, `primary-container #254777`, `on-primary-container #D6E3FF`. Chú thích tỷ lệ `chart-*-dark` đo lại trên `#1C1D21` (thấp nhất 3.77) |
| `typography` | 13 token Plus Jakarta Sans | 14 token Inter; mới `group-title` 13/700; `body-lg` 15, `body-sm` 12.5/500, `label-lg` 15/600, `headline-*` 700, `display-*` và `currency-display` 34/800 lh 44, `currency-body` 15/700 |
| `rounded` | 4 · 8 · 12 · 16 · 24 · full | 4 · 10 · 14 (ô nhập, nút) · 18 (thẻ) · 22 (hero, hộp thoại) · full |
| `elevation` | 7 + 7, bóng pha sắc jade | 8 + 8, bóng trung tính; `level-1` = bóng thẻ của Vuong; `level-1-row` = núm/phím; `level-hero` mới; thanh là đường mảnh |
| `components` | `button-secondary` có viền; ô nhập viền; 5 kiểu bộ chọn; `summary-card` Home | Bỏ `button-secondary`; thêm `button-tonal`, `button-danger-tonal`, `segmented-control`, `hero-card`, `grouped-list`, `danger-zone`, `bottom-action-bar`; `text-field`, `date-time-field`, `amount-input` thành ô lõm; `type-selector`, `view-switcher`, `segmented-tabs` trỏ về `segmented-control`; `settings-row`, `account-card`, `account-group-header`, `summary-strip`, `summary-card`, `day-group`, `transaction-row`, `day-group-header`, `quick-entry-tile`, `keypad-key*`, `announcement-banner`, `template-chip`, `chart-frame`, `book-table`, `checkbox`, `picker-sheet`, `primary-tabs`, `scope-note`, `page-layout` theo token mới; chỗ tham chiếu `button-secondary` → `button-tonal` |
| Brand & Style | Modern Tactile Minimalism, jade | Calm Layers: ba tầng, một con số chính, hero navy + champagne |
| Colors › bullet | Jade; Bề mặt theo flex + ngoại lệ Story 4.20 | Primary của chủ đề; Bề mặt cố định 3 tầng; Chữ 3 bậc + tiêu đề nhóm, sàn 5.5; thêm Danger tonal, Hero accent; quy tắc chọn của `segmented-control` và chữ trên hero |
| Colors › Chủ đề màu | Chủ đề đổi brand và nền | Chủ đề chỉ đổi 6 vai trò nhấn; đo 11 chủ đề; hero tí hon ở ô xem trước |
| Colors › Độ tương phản | 30 / 29 hàng theo chủ đề A | 38 / 39 hàng đo trên giá trị thật + bảng "Thành phần Calm Layers" (tonal, hero, segmented, tách tầng) |
| Bề mặt thẻ tối (Story 4.20) | Bảng đo `#1F2327` | Ghi là đã thay bởi Calm Layers |
| Typography, Layout, Elevation, Shapes | Plus Jakarta; roundness 8; bóng jade | Viết lại theo Inter, thang bo góc mới, ba tầng, khoảng cách nhóm 24 / vùng nguy hiểm 32 |
| Components (thân) | — | Thêm "Quy tắc Calm Layers cho mọi màn" và mô tả 7 thành phần mới; sửa mô tả các thành phần đổi |
| Do's and Don'ts | — | 7 hàng mới (ba tầng, tiêu đề nhóm, nút, ô nhập, một con số, một bộ chọn, Inter); sửa 4 hàng |
| Open items | O-12 mở | O-12 đóng; thêm O-13 (màu primary deepBlue) và O-14 (giới hạn tương phản Calm Layers) |

### EXPERIENCE.md

| Chỗ | Cũ | Mới |
|---|---|---|
| `updated` | 2026-12-10 | 2026-12-11 |
| §IA › Màn con và bottom-nav | — | S12 có `bottom-action-bar` trên bottom-nav |
| Vị trí H | Rời Hộ, Xoá Hộ cuối S21 | … trong nhóm "Vùng nguy hiểm", cách xa "Tạo Lời mời" |
| Bảng bề mặt S12 | Sửa · Sao chép · Xoá trên thanh trên | Hero header, nhóm Thông tin / Lịch sử sửa, Sao chép trên thanh trên, Sửa + Xoá ở thanh đáy |
| Bảng bề mặt S21 | Rời Hộ, Xoá Hộ cuối màn | … trong nhóm "Vùng nguy hiểm" |
| Nội dung S34 | Danh sách `settings-row` | Mỗi nhóm là `grouped-list`; Xoá tài khoản vào nhóm "Vùng nguy hiểm" cuối `[ASSUMPTION]`; mô tả nhóm của S23 |
| Component Patterns | top-app-bar S12 có Sửa/Xoá; view-switcher, segmented-tabs, settings-row | S12 chỉ Sao chép trên thanh; thêm hàng `segmented-control`, `grouped-list`, `danger-zone`, `hero-card`, `bottom-action-bar` (hành vi) |
| S11 › Loại | type-selector | vẽ bằng `segmented-control` |
| Accessibility › S12 | quay lại → tiêu đề → Sửa → Sao chép → Xoá | quay lại → tiêu đề → Sao chép → nội dung → Xoá → Sửa Giao dịch |
| HV-21 | Cuối S21 | Cuối S21, nhóm "Vùng nguy hiểm" |
| Sổ giả định | — | Một dòng cho giả định Calm Layers |

### PRD, ARCHITECTURE-SPINE.md

Không đổi. Spine không có quyết định về màu bề mặt hay font; quy tắc import và `color_literal_scan` vẫn áp.

### epics.md

- Epic List: thêm **Epic 19: Giao diện Calm Layers** (FR-25 phần hiển thị, NFR-11; không FR mới).
- Inventory UX-DR: thêm **UX-DR481–UX-DR496** (UX-DR456–480 ghi là đã có chủ ở các PR mở).
- Thêm `## Epic 19` với 5 story đầy đủ Given/When/Then:
  - **19.1** Token Calm Layers, chủ đề chỉ đổi màu nhấn và font Inter
  - **19.2** Thành phần dùng chung Calm Layers
  - **19.3** Cài đặt, Hộ, Danh mục, Ngân sách và Thành viên theo nhóm thẻ
  - **19.4** Trang chủ, Sổ, Chi tiết Giao dịch và Form ghi theo Calm Layers
  - **19.5** Báo cáo, Tài khoản, bản web và rà chế độ tối
- Mỗi story ghi rõ "không đổi logic hay dữ liệu", golden (Windows trong story, Linux ở QA của epic), test tương phản theo 11 chủ đề, kiểm 200% (`layout_stress_test`), bước `integration_test` có `takeScreenshot`.

### sprint-status.yaml

Sinh lại bằng `bmad-sprint-planning` (`sprint_plan.py generate`): 142 mục giữ nguyên trạng thái, thêm `epic-19: backlog`, 5 story `backlog`, `epic-19-retrospective: optional`.

### Mockup

`mockups/calm-layers.html` và `mockups/calm-layers/` (ảnh trước) thêm vào repo như tham chiếu đã duyệt. Mục 2–3 của mockup còn ghi bảng màu nháp (`#EDF0F5`, `#3F4856`, `#566070`, `#384150`, `#0D1117`, `#171C24`); DESIGN.md ghi rõ frontmatter thắng. Mockup ghi nhầm mã màn: "Chi tiết Giao dịch (S8)" là **S12** theo EXPERIENCE; Cài đặt Hộ là **S23**.

## 6. Bàn giao

**Phạm vi:** Moderate → Developer (bmad-build-auto qua `run_epic.sh 19 --batch`), Vuong duyệt giả định §7 và PR của epic.

**⚠ Thứ tự merge (bắt buộc).** Test Flutter (`test/support/design_md.dart`, `design_tokens_test.dart`, `contrast_test.dart`, các `*_design_md_test.dart`) đọc frontmatter DESIGN.md và so với theme của app. PR này chỉ có tài liệu nên CI bỏ qua, nhưng **ngay khi nó vào `main`, mọi PR code tiếp theo sẽ đỏ** (47 ≠ 42 màu, font Inter ≠ Plus Jakarta Sans, 38/39 hàng tương phản…) cho tới khi Story 19.1 cập nhật app. Vì vậy:

1. **Không merge PR tài liệu này vào `main` riêng lẻ** trong khi `run_epic.sh` đang chạy Epic 14 hay khi các PR của Epic 15–18 / Story 9.5 còn chờ CI.
2. Cách đề xuất: dùng nhánh này làm gốc cho `auto/epic-19` (hoặc merge nó vào nhánh epic), để token DESIGN.md và Story 19.1 lên `main` **trong cùng một PR**. Phương án khác: giữ PR này mở, merge ngay trước PR epic 19 và không merge PR code nào khác ở giữa.
3. Story 19.1 ghi rõ: cập nhật theme app và mọi test đọc DESIGN.md trong cùng thay đổi.

**Trách nhiệm:**
- Developer: làm 19.1 → 19.5 theo thứ tự; không đổi logic, dữ liệu, ARB key cũ; chụp golden Windows trong story, Linux ở QA của epic.
- Vuong: xác nhận §7 (O-13 đã quyết: navy `#223A5E`; còn O-14 giới hạn tương phản) trước hoặc khi duyệt Story 19.1/19.2; duyệt GIF trước/sau của PR epic.
- Epic 15–18, Story 9.5 (PR mở): sau khi 19.2 xong, màn mới dùng `GroupedList`, `TonalButton`, `SegmentedControl`, ô lõm; nếu chúng merge trước Epic 19 thì 19.3–19.5 vẽ lại luôn màn của chúng.

**Tiêu chí thành công:** mọi màn trong mockup khớp ba tầng; không còn `OutlinedButton` trong `lib/presentation/`; một kiểu bộ chọn; `contrast_test` xanh cho 11 chủ đề với sàn 5.5 cho chữ trung tính; golden 200% không cắt dấu tiếng Việt; không test logic/dữ liệu nào đổi.

## 7. Giả định chưa được Vuong xác nhận

| # | Giả định | Ở đâu | Lý do / phương án khác |
|---|---|---|---|
| A1 | Chữ nút nguy hiểm `#AD2045` thay `#B4234A` | DESIGN `on-danger-tonal` | `#B4234A` trên `#FCE8EC` chỉ 5.46:1, dưới sàn 5.5 Vuong đặt; `#AD2045` cùng sắc cho 5.83:1. Khác: giữ `#B4234A` và nhạt nền thành `#FDEEF1` (5.69:1) |
| A2 | Nút nguy hiểm tối: nền `#3A1C25`, chữ `#FDA4AF` (8.09:1) | DESIGN `danger-tonal-dark` | Lấy từ máy tối của mockup |
| A3 | Màu số tiền Thu/Chi giữ ngưỡng 4.5, không theo sàn 5.5 | DESIGN Độ tương phản | Màu ngữ nghĩa không đổi (quyết định 9); `income-text` trên nền màn / ô nhập 4.91, trên hàng chọn 4.62; `expense-text` trên hàng chọn 5.29 |
| A4 | ~~Primary deepBlue giữ `#3F5F90`~~ → **Vuong chốt 11/12/2026: navy `#223A5E`** (`keepPrimary` ở chế độ sáng; tối giữ `#A8C8FF`; chủ đề có seed < 4.5:1 trên trắng giữ tông 40) | DESIGN O-13 (đã quyết) | Trắng trên `#223A5E` 11.44:1 |
| A5 | Hero dùng `on-primary-fixed-variant` của bảng màu **sáng** (tông 30) làm gốc gradient, ở cả hai chế độ | DESIGN `hero-card` | Primary tông 40 cho chữ trắng chỉ 4.88:1 ở điểm sáng của gradient; tông 30 cho 9.35:1 ở gốc |
| A6 | Hero chỉ ở Home, S24, S12; S26/S27 giữ `summary-card` | DESIGN `hero-card`, Story 19.5 | Quyết định 5 để ngỏ "màn khác" |
| A7 | S12 dùng hero **navy** (theo quyết định 5), không phải thẻ trắng như hình mockup B | DESIGN `hero-card`, Story 19.4 | Mockup B vẽ thẻ trắng có số đỏ; quyết định 5 ghi hero cho đầu Chi tiết Giao dịch |
| A8 | Số tiền trên hero trắng có dấu, không màu Thu/Chi | DESIGN Quy tắc màu | Màu Thu/Chi trên navy không đạt 4.5 ở điểm sáng; mockup cũng vẽ trắng |
| A9 | Núm `segmented-control` / rãnh 1.27:1 (tối 1.34:1) là giới hạn đã chấp nhận, bù bằng chữ 700 + bóng + semantics | DESIGN O-14 | WCAG 1.4.11 muốn 3:1 cho chỉ báo trạng thái; kiểu iOS Vuong chọn không đạt |
| A10 | Ô nhập không viền (ô / thẻ 1.12:1) nhận diện nhờ nhãn luôn hiện | DESIGN O-14 | Như iOS; có thể thêm viền 1px `outline-variant` nếu cần |
| A11 | Viền thẻ dùng `outline-variant` đặc (`#E9E9EE` / `#2B2D33`) thay rgba(17,24,39,.06) | DESIGN `grouped-list` | Token màu chỉ nhận hex đặc; nhìn gần như nhau |
| A12 | Bóng trung tính, không pha màu primary (kể cả nút chính) | DESIGN `elevation` | Mockup pha navy 28% cho nút chính; token `elevation` không theo chủ đề |
| A13 | Thang bo góc: DEFAULT 10, md 14, lg 18, xl 22 (hộp thoại và sheet cũng 22) | DESIGN `rounded` | Mockup: thẻ 18, nút/ô 14, hero 22, núm 10 |
| A14 | Typography: `body-lg` 15, `body-sm` 12.5/500, `label-lg` 15/600, `currency-body` 15/700, `display-*` 800, line-height 44 cho số 34 | DESIGN `typography` | Theo mockup; chiều cao dòng kiểm lại ở Story 19.1 |
| A15 | Token typography mới `group-title` (14 token) | DESIGN `typography` | Tiêu đề nhóm 13/700 không khớp token nào có sẵn |
| A16 | Nút chính tắt = nút đặc mờ 40% | DESIGN `button-primary` | Vuong chê nút tắt xám như ô trống |
| A17 | Rời Hộ, Xoá Hộ vẫn ở S21 (trong "Vùng nguy hiểm"), không dời sang Cài đặt Hộ như hình web của mockup | EXPERIENCE H, HV-21 | Giữ vị trí hiện có để không đổi hành vi điều hướng |
| A18 | Xoá tài khoản vào nhóm "Vùng nguy hiểm" cuối S34 | EXPERIENCE S34 | Quyết định 4 nêu hành động phá huỷ; vẫn 3 chạm từ Home |
| A19 | S12: Xoá và Sửa cạnh nhau ở thanh đáy (Xoá đầu, Sửa cuối) dù quy tắc chung "không sát nút chính" | DESIGN `bottom-action-bar` | Quyết định 6 chỉ định thanh đáy này; tách bằng vị trí đầu/cuối và màu |
| A20 | Bottom-nav giữ chỉ báo `primary` đặc (không đổi sang pill tonal như mockup) | DESIGN `bottom-nav` | Giữ để không đổi chỉ báo đã kiểm tương phản; đổi sang pill tonal cần đo lại |
| A21 | Icon Danh mục và vòng Ghi nhanh giữ hình tròn (mockup vẽ ô vuông bo góc) | DESIGN `quick-entry-tile`, `category-icon` | Quyết định không nhắc hình icon |
| A22 | Báo cáo giữ chọn Thu/Chi bằng ô của `summary-strip` (Story 4.16), không dùng segmented Thu/Chi như mockup F | Story 19.5 | Chỉ thị giác, không đổi hành vi |
| A23 | S11 giữ Danh mục và Tài khoản tiền xếp dọc (mockup E vẽ cạnh nhau) | Story 19.4 | EXPERIENCE §S11 định thứ tự trường; chỉ thị giác |
| A24 | Expanded: nhóm ngắn của màn Cài đặt có thể đứng hai cột | DESIGN `page-layout`, Story 19.3 | Như hình web của mockup |
| A25 | Màu ngoài quyết định: `surface-container #EBEBF0`, `-highest #DCDCE3`, `outline #75757F`, `outline-field #8A8A94`, `inverse-surface #2C2D33`; tối `container #2A2C31`, `high #303238`, `highest #3A3C43`, `outline #8E9099`, `outline-field #73767F`, `inverse #E4E5EA` | DESIGN `colors` | Nối thang bề mặt giữa các giá trị Vuong chốt, mỗi cặp đạt ngưỡng |
| A26 | Nút tonal tối dùng `primary-container` / `on-primary-container` của chủ đề (không phải primary 16%) | DESIGN `button-tonal` | `primary-dark` trên nền primary 16% chỉ 3.87:1 |
| A27 | S30: link "Thêm Danh mục con" không lặp xuống dòng trên mỗi hàng; hành động vẫn tới được bằng cùng số chạm | Story 19.3 | Bản rà soát chê lặp chi tiết; giữ hành vi |
| A28 | Chủ đề nào sau này trượt ngưỡng thì nâng một tông hoặc bỏ khỏi danh sách | DESIGN Chủ đề màu | Đo 11/12: cả 11 chủ đề đạt |

## 8. Số đo tương phản chính (WCAG 2.x, 11/12/2026)

- **Sáng:** chữ chính / thẻ 17.46, / nền 15.62; chữ phụ / thẻ 10.93, / nền 9.78; meta / thẻ 6.61, / nền và ô nhập 5.91; tiêu đề nhóm / nền 10.08; chữ nút nguy hiểm 5.83; primary deepBlue / thẻ 6.46; chữ nút tonal 5.60 (primary trên nền tonal 10%); thẻ / nền 1.12.
- **Tối:** chữ chính / thẻ 14.86, / nền 16.54, / ô 13.02; chữ phụ / thẻ 10.40; meta / thẻ 7.70, / ô 6.74; tiêu đề nhóm / nền 12.17; chữ nút nguy hiểm 8.09; primary / thẻ 9.92; chữ nút tonal 7.25; thẻ / nền 1.11.
- **11 chủ đề:** primary / `#FFFFFF` 6.43–6.50; primary-dark / `#1C1D21` 9.86–9.93; chữ tonal sáng 5.54–5.62, tối 7.20–7.31 — không chủ đề nào trượt.
- **Hero (deepBlue):** trắng / gốc 9.35; trắng 80% / gốc 6.64; trắng / chip 7.16; trắng / điểm sáng nhất 6.72.
- **Giới hạn đã chấp nhận (chờ xác nhận):** núm / rãnh 1.27 (tối 1.34); ô / thẻ 1.12 (tối 1.14).
