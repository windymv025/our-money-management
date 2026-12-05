# Sprint Change Proposal — Bộ icon mới: Material Symbols Rounded và icon Danh mục Phosphor duotone

- **Ngày:** 05/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt (Vuong, 05/12/2026); đã áp dụng vào PRD, spine, DESIGN.md, EXPERIENCE.md, epics.md
- **Phân loại:** Moderate (thêm 2 story vào Epic 4, sửa tài liệu UX, PRD, spine; không đổi phạm vi MVP)

## 1. Tóm tắt vấn đề

**Nguồn:** phản hồi của chủ sản phẩm khi dùng bản dev sau Epic 3 ("bộ icon này không đẹp"). Loại: yêu cầu mới từ người dùng, không phải lỗi kỹ thuật.

**Bằng chứng (code trên `main`, 7a4172b):**

- App dùng Material Icons có sẵn của Flutter (`uses-material-design: true`, lớp `Icons.*`), 154 chỗ trong `lib/`; chỉ 31 chỗ là bản `_outlined`, 123 chỗ là bản tô đặc mặc định. Nét dày, góc cứng, trộn đặc với viền trong cùng một màn.
- DESIGN.md (§Components "Nền chung") đã quy định "Material Symbols Outlined; tô đặc chỉ cho trạng thái đang chọn" (UX-DR28), nhưng code chưa theo: Material Icons không phải Material Symbols.
- Danh mục chưa có icon: `CategoryIcon` (`lib/presentation/common/category_icon.dart`) vẽ chữ cái đầu của tên trên nền `surface-container-high`. Bộ Danh mục mặc định (`functions/src/commands/default_categories.ts`) ghi rõ "no icons". Money Manager có icon (emoji) cho mỗi Danh mục.

**Quyết định của chủ sản phẩm (05/12/2026):**

1. Toàn app đổi sang package `material_symbols_icons`, kiểu **Rounded**, nét mảnh (weight 300), không tô (fill 0); tô đặc (fill 1) chỉ cho trạng thái đang chọn.
2. Icon Danh mục dùng thêm bộ **Phosphor duotone** (`phosphor_flutter`): Danh mục có trường icon, bộ mặc định có sẵn icon, Chủ hộ chọn icon từ bộ tuyển sẵn khi tạo/sửa Danh mục.
3. Hai story mới đặt vào **Epic 4** (4.8, 4.9).

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story kích hoạt | [x] | Không có story kích hoạt; phản hồi trực quan sau Epic 3 |
| 1.2 Vấn đề cốt lõi | [x] | Yêu cầu mới: thẩm mỹ icon + Danh mục thiếu icon |
| 1.3 Bằng chứng | [x] | Xem §1 |
| 2.1 Epic hiện tại (6) | [x] | Không đổi phạm vi Epic 6; icon thêm vào Epic 4 (4.1–4.7 đã xong, epic vẫn `in-progress`) |
| 2.2 Thay đổi cấp epic | [x] | Sửa phạm vi Epic 4 (thêm story, FR-12 một phần) |
| 2.3 Epic tương lai | [x] | Epic 7–13: màn mới dùng `Symbols.*`; Epic 9 (nhập Money Manager): Danh mục nhập không có icon |
| 2.4 Epic thừa / epic mới | [N/A] | Không |
| 2.5 Thứ tự epic | [x] | Chạy 4.8, 4.9 ngay sau khi Epic 6 merge, trước Epic 7, để các màn sau viết thẳng bằng bộ icon mới |
| 3.1 PRD | [!] | FR-12 thêm icon Danh mục + ghi khác Money Manager có chủ đích |
| 3.2 Kiến trúc | [!] | Spine §Stack thêm 2 package; trường `icon` của `categories`; Rules |
| 3.3 UX | [!] | DESIGN.md: Icon, picker-sheet, transaction-row, O-8, form Danh mục; EXPERIENCE.md: S30 |
| 3.4 Tài liệu khác | [x] | Golden (Windows + Linux) chụp lại; `docs/` không nhắc bộ icon |
| 4.1 Điều chỉnh trực tiếp | [x] | Khả thi, chọn |
| 4.2 Rollback | [N/A] | Không có gì cần hoàn tác |
| 4.3 Xem lại MVP | [N/A] | MVP không đổi |

### Epic

- **Epic 4** (4.1–4.7 đã xong; epic vẫn `in-progress`): thêm Story 4.8 (đổi bộ icon toàn app) và Story 4.9 (icon Danh mục). Không đụng 4.1–4.7. `run_epic.sh 4 --batch` sẽ chỉ chạy 4.8 rồi 4.9.
- **Epic 5** (đã merge, #46): màn hình của nó dùng `Icons.*`; Story 4.8 đổi luôn.
- **Epic 6** (đang chạy trên nhánh `auto/epic-6`): không đổi phạm vi, không sửa phần Epic 6 trong `epics.md`. Màn Epic 6 thêm vẫn dùng `Icons.*`; Story 4.8 chạy sau khi Epic 6 merge nên đổi cả chúng.
- **Story 1.11** (chủ đề deepBlue, backlog): lớp phụ duotone dùng token `primary`, nên theo chủ đề đang chọn; hai story không phụ thuộc nhau.
- **Epic 9:** Danh mục tạo từ file Money Manager không mang icon (để trống, hiện chữ cái đầu); Chủ hộ gán icon sau ở S30.
- **Epic 7–13:** quy tắc chung: icon mới chỉ dùng `Symbols.*` (Rounded) hoặc icon Danh mục qua `CategoryIcon`.

### Tài liệu

- **PRD FR-12:** Danh mục có icon tuỳ chọn, chọn từ bộ tuyển sẵn; bộ mặc định có icon; khác Money Manager có chủ đích (emoji → bộ icon đồng bộ).
- **Spine:** §Stack thêm `material_symbols_icons` 4.2960.0 và `phosphor_flutter` 2.1.0; `categories` có trường `icon` (khoá trong catalog của app, hoặc null).
- **DESIGN.md:** dòng Icon; frontmatter `picker-sheet` / `transaction-row`; O-8; component mới `category-icon-picker`.
- **EXPERIENCE.md:** S30 tạo/sửa Danh mục có ô chọn icon.
- **epics.md:** UX-DR28 sửa; UX-DR407, UX-DR408 mới; Story 4.8, 4.9; FR coverage FR-12 thêm Epic 4; dòng FR/UX-DR của Epic 4.
- **sprint-status.yaml:** thêm 2 khoá story (qua `bmad-sprint-planning`, không sửa tay).

### Kỹ thuật

- Thêm 2 dependency vào `pubspec.yaml`; bỏ dần `Icons.*` (154 chỗ); thêm kiểm tra trong `tool/check_imports.dart` hoặc lint để cấm `Icons.` trong `lib/`.
- Icon fonts được tree-shake ở bản release (Android, web) vì chỉ dùng `IconData` hằng; catalog icon Danh mục là map hằng nên cũng tree-shake được. **Rủi ro cần kiểm ở 4.8:** trục biến thiên (fill, weight) của font Material Symbols phải còn sau tree-shake ở bản release trên Android và web.
- Danh mục: trường `icon` (string hoặc null), Rules kiểm kiểu và độ dài, có test; Command `create_household` ghi icon cho bộ mặc định.
- Golden test: chụp lại toàn bộ (Windows trong story, Linux ở bước QA của epic).

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp (Direct Adjustment):** thêm 2 story vào Epic 4 và cập nhật tài liệu; không rollback, không đổi MVP.

- **Lý do:** thay đổi thuần giao diện cộng một trường dữ liệu tuỳ chọn; làm trước Epic 7 thì các màn của Epic 7–13 viết thẳng bằng bộ icon mới.
- **Công sức:** Story 4.8 vừa (nhiều file, phần lớn thay thế cơ học + chụp lại golden); Story 4.9 vừa (model, Rules, Command, màn S30, bộ chọn).
- **Rủi ro:** thấp–vừa. Xung đột merge với nhánh `auto/epic-6` đang chạy (cùng sửa nhiều màn) → chạy 4.8 sau khi Epic 6 merge. Rủi ro tree-shake trục biến thiên (xem §2).
- **Ảnh hưởng tiến độ:** thêm 2 story vào Epic 4; không đổi mốc khác.

## 4. Đề xuất sửa chi tiết

### 4.1 PRD — FR-12 Danh mục

```
Section: #### FR-12: Danh mục (thêm sau gạch đầu dòng "Khác Money Manager có chủ đích" hiện có)

OLD:
(không có)

NEW:
- Mỗi Danh mục có thể có một icon, chọn từ bộ icon tuyển sẵn của app (Phosphor duotone); Danh mục chưa có icon hiện chữ cái đầu của tên. Bộ Danh mục mặc định (FR-44) có sẵn icon. Chỉ Chủ hộ đổi icon (cùng quyền với sửa Danh mục). Danh mục nhập từ Money Manager (FR-30) hoặc từ Excel (FR-57) không mang icon. `[ASSUMPTION]`
- **Khác Money Manager có chủ đích:** Money Manager dùng emoji làm icon Danh mục; OurMoney dùng một bộ icon vẽ đồng bộ (Phosphor duotone) để icon trông như nhau trên Android và web, không phụ thuộc phông emoji của máy (quyết định của chủ sản phẩm, 05/12/2026).
```

Lý do: icon Danh mục là tính năng chung với Money Manager; quy tắc parity buộc ghi rõ khác biệt có chủ đích.

### 4.2 Kiến trúc — ARCHITECTURE-SPINE.md

```
Section: ## Stack (bảng)

NEW (thêm dòng):
| material_symbols_icons / phosphor_flutter | 4.2960.0 / 2.1.0 |
```

```
Section: Cây dữ liệu Firestore, dòng households/{hid}/categories/{id}

OLD:
households/{hid}/categories/{id}
NEW:
households/{hid}/categories/{id}            icon: khoá trong catalog icon Danh mục của app (string ≤ 40) hoặc null
```

Lý do: ghi phiên bản đã chọn (pub.dev ngày 05/12/2026) và trường mới để Rules, Command, app thống nhất. Khoá là chuỗi ổn định (ví dụ `fork-knife`), không lưu codepoint: app phiên bản cũ gặp khoá lạ thì hiện chữ cái đầu.

### 4.3 UX — DESIGN.md

```
Section: §Components "Nền chung", dòng Icon (line ~1060)

OLD:
- **Icon** — Material Symbols Outlined; biểu tượng tô đặc chỉ cho trạng thái đang chọn.

NEW:
- **Icon** — Material Symbols **Rounded** (package `material_symbols_icons`), weight 300, grade 0, fill 0; fill 1 chỉ cho trạng thái đang chọn (mục bottom-nav, sidebar, đoạn chọn đang chọn). Cỡ theo từng thành phần (24 mặc định). Không dùng `Icons.*` của Flutter. Ngoại lệ duy nhất: icon Danh mục (xem `category-icon`).
- **category-icon** — icon Danh mục là Phosphor **duotone** (package `phosphor_flutter`) trong vòng tròn 40px `{colors.surface-container-high}`; glyph 22px, nét chính `{colors.on-surface-variant}`, lớp phụ `{colors.primary}` độ mờ 0.20 `[ASSUMPTION]`. Danh mục chưa có icon (hoặc khoá icon lạ): chữ cái đầu như hiện nay. Chuyển khoản: `swap_horiz` (Symbols Rounded) trên `{colors.surface-container-highest}`.
```

```
Section: frontmatter components.picker-sheet

NEW (thêm khoá):
    categoryIconGlyphSize: 22px
    categoryIconSet: phosphor-duotone
```

```
Section: §Components, component mới (sau picker-sheet)

NEW:
- **category-icon-picker** — trong form tạo/sửa Danh mục (S30): hàng "Icon" hiện icon hiện tại; chạm mở sheet lưới 6 cột (điện thoại) / 8 cột (rộng) các icon tuyển sẵn, chia nhóm (Ăn uống, Đi lại, Nhà cửa, Mua sắm, Sức khoẻ, Giáo dục, Giải trí, Gia đình, Thu nhập, Khác); ô 48×48, ô đang chọn viền 2px `{colors.primary}` + huy hiệu `check`; có ô "Không icon" (chữ cái đầu). Có ô tìm theo tên icon (vi, en). Mỗi ô có nhãn cho trình đọc màn hình (tên icon theo ngôn ngữ app).
```

```
Section: Open questions, O-8

OLD:
- **O-8 Nền icon Danh mục** — trung tính `{colors.surface-container-high}` `[ASSUMPTION]`.
NEW:
- **O-8 Nền icon Danh mục** — trung tính `{colors.surface-container-high}`; glyph Phosphor duotone, lớp phụ `{colors.primary}` 0.20 `[ASSUMPTION]` — xem lại trên bản dev sau Story 4.9 (sáng và tối).
```

### 4.4 UX — EXPERIENCE.md

```
Section: bảng màn hình, dòng S30

OLD:
| S30 | Danh mục (hai cấp; tạo, sửa, ẩn, sắp xếp) | ...
NEW:
| S30 | Danh mục (hai cấp; tạo, sửa, ẩn, sắp xếp; chọn icon) | ...
```

### 4.5 epics.md

```
UX-DR28 OLD:
UX-DR28: **Icon set.** Material Symbols Outlined; biểu tượng tô đặc (filled) chỉ dùng cho trạng thái đang chọn. (DESIGN §Components "Nền chung", line ~1060)
UX-DR28 NEW:
UX-DR28: **Icon set.** Material Symbols Rounded (`material_symbols_icons`), weight 300, fill 0; fill 1 chỉ cho trạng thái đang chọn; không dùng `Icons.*` của Flutter; icon Danh mục là ngoại lệ (UX-DR407). (DESIGN §Components "Nền chung"; Sprint Change Proposal 05/12/2026)
```

```
NEW (sau UX-DR406):
UX-DR407: **category-icon.** Icon Danh mục Phosphor duotone trong vòng tròn 40px `surface-container-high`, glyph 22, nét chính `on-surface-variant`, lớp phụ `primary` 0.20 [ASSUMPTION]; chưa có icon hoặc khoá lạ → chữ cái đầu; Chuyển khoản → `swap_horiz` trên `surface-container-highest`. (DESIGN §Components "Nền chung")
UX-DR408: **category-icon-picker.** Hàng "Icon" trong form Danh mục (S30) mở sheet lưới 6/8 cột icon tuyển sẵn chia nhóm, ô 48, ô chọn viền `primary` + `check`, ô "Không icon", ô tìm (vi, en), nhãn trình đọc màn hình cho từng ô. (DESIGN §Components)
```

```
Epic 4 header — dòng FRs / UX-DR

NEW: thêm "FR-12 (icon Danh mục)" vào **FRs:**, thêm "UX-DR28, UX-DR407, UX-DR408" vào **UX-DR bổ sung**.
FR coverage map, dòng FR-12: thêm "Epic 4 (icon Danh mục)".
```

```
NEW — Story 4.8 (sau Story 4.7):

### Story 4.8: Bộ icon Material Symbols Rounded

As a người dùng OurMoney,
I want icon trong app nhẹ nhàng, đồng bộ và hiện đại,
So that app dễ nhìn và trông như một sản phẩm hoàn chỉnh.

**Acceptance Criteria:**

**Given** mọi màn hình đã có
**When** hiển thị icon
**Then** icon lấy từ `material_symbols_icons` kiểu Rounded, weight 300, fill 0; không còn `Icons.*` nào trong `lib/` (UX-DR28)

**Given** bottom-nav, sidebar-nav, view-switcher, segmented-tabs, type-selector
**When** một mục đang chọn
**Then** icon của mục đó fill 1, các mục khác fill 0; trạng thái chọn vẫn có nền/chữ đậm như cũ, không chỉ dựa vào icon (UX-DR18, UX-DR28)

**Given** bản release Android (`--flavor dev --release`) và web (`flutter build web --release`)
**When** mở các màn có icon đang chọn
**Then** fill và weight hiển thị đúng sau tree-shake icon; nếu trục biến thiên mất sau tree-shake thì ghi lại cách xử lý đã chọn trong spec (ví dụ dùng font tĩnh của package) và có test hoặc bước kiểm tay ghi trong Verification

**Given** `tool/check_imports.dart` (hoặc lint tương đương)
**When** chạy trên `lib/`
**Then** báo lỗi nếu có `Icons.` của Flutter, để màn mới không quay lại bộ cũ

**Given** golden test
**When** chạy
**Then** golden Windows chụp lại trong story, golden Linux chụp lại ở bước QA của epic; spine §Stack ghi `material_symbols_icons` 4.2960.0
```

```
NEW — Story 4.9 (sau Story 4.8):

### Story 4.9: Icon Danh mục Phosphor duotone

As a Chủ hộ,
I want mỗi Danh mục có icon riêng và tự chọn được icon,
So that cả nhà nhận ra Danh mục trong Sổ và báo cáo chỉ bằng một cái liếc.

**Acceptance Criteria:**

**Given** Danh mục (`households/{hid}/categories/{id}`)
**When** lưu
**Then** có trường `icon`: khoá trong catalog icon Danh mục của app (chuỗi `[a-z0-9-]`, ≤ 40 ký tự) hoặc null; Rules kiểm kiểu và độ dài, chỉ Chủ hộ ghi như các trường khác, có test Rules (FR-12, FR-5)

**Given** Hộ mới tạo qua Command `create_household`
**When** ghi bộ Danh mục mặc định
**Then** mỗi Danh mục mặc định có icon phù hợp từ catalog (ví dụ Ăn uống `fork-knife`, Đi lại `bus`, Lương `money`), có test Command (FR-12, FR-44)

**Given** S30, form tạo hoặc sửa Danh mục (Chủ hộ)
**When** chạm hàng "Icon"
**Then** mở `category-icon-picker`: lưới icon tuyển sẵn chia nhóm, ô tìm theo tên (vi, en), ô "Không icon"; chọn xong form hiện icon mới, Lưu ghi qua use case hiện có (UX-DR408, FR-12)

**Given** Danh mục có icon
**When** hiện ở transaction-row, picker-sheet chọn Danh mục, báo cáo theo Danh mục, Thùng rác, Ngân sách
**Then** `CategoryIcon` vẽ Phosphor duotone theo UX-DR407 ở cả sáng lẫn tối; Danh mục không có icon hoặc khoá lạ (app cũ gặp catalog mới) hiện chữ cái đầu; trình đọc màn hình vẫn bỏ qua icon vì tên luôn đứng cạnh (UX-DR407)

**Given** Hộ đã có từ trước (bản dev)
**When** mở app sau story này
**Then** Danh mục cũ không có icon vẫn hiện chữ cái đầu; không có migration tự động gán icon `[ASSUMPTION]`

**Given** catalog icon Danh mục
**When** build release
**Then** là map hằng (khoá → `PhosphorIconData` duotone + tên vi/en) trong `presentation/`, để icon được tree-shake; spine §Stack ghi `phosphor_flutter` 2.1.0
```

## 5. Bàn giao triển khai

- **Phạm vi:** Moderate — thêm story vào backlog, sửa tài liệu; Developer agent triển khai qua pipeline.
- **Người nhận:**
  - Tài liệu (ngay, nhánh `docs/icon-sets`): cập nhật PRD, spine, DESIGN.md, EXPERIENCE.md, epics.md theo §4; chạy `bmad-sprint-planning` để thêm khoá `4-8-…`, `4-9-…` vào `sprint-status.yaml`; PR docs-only, merge khi pipeline Epic 6 không ở giữa một phiên `claude -p`.
  - Developer (pipeline `run_epic.sh 4 --batch`): Story 4.8 rồi 4.9, sau 4.1–4.7. Chạy sau khi Epic 6 đã merge, trước Epic 7, để tránh xung đột trên các màn hình.
- **Tiêu chí thành công:** không còn `Icons.*` trong `lib/`; trạng thái chọn có fill 1 trên Android và web bản release; Danh mục mặc định của Hộ mới có icon; Chủ hộ đổi được icon ở S30; Danh mục không icon vẫn hiện chữ cái đầu; mọi test (Flutter, Rules, Functions, Android automation) xanh.
