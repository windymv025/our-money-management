---
title: 'Sprint Change Proposal — Chủ đề màu deepBlue và bộ chọn chủ đề'
date: '2026-12-05'
author: Vuong (chủ sản phẩm), soạn cùng Claude (bmad-correct-course)
mode: batch
scope: Moderate
status: approved
---

# Sprint Change Proposal — Chủ đề màu deepBlue và bộ chọn chủ đề

## 1. Tóm tắt vấn đề

Sau khi xem app ở Epic 1–5, chủ sản phẩm thấy bảng màu hiện tại (jade `#0F766E` trên nền ngả tím lavender `#FAF8FF`, `#EAEDFF`, chủ đề A trong DESIGN.md) **nhìn chán**. Điểm thứ hai là hình dạng component. Điểm thứ ba là app có ít animation.

Bằng chứng: ngày 2026-12-05, chủ sản phẩm so sánh các mockup của màn Sổ. Trước hết là bản HTML có 5 bảng màu và 3 kiểu component. Sau đó là màn Sổ dựng bằng Flutter thật (widget Material 3, render qua golden test trong một app nháp) với 15 bộ màu của thư viện `flex_color_scheme` 9.0.0. Chủ sản phẩm chọn **`FlexScheme.deepBlue`** (navy, primary `#223A5E`, tối `#748BAC`).

Chủ sản phẩm quyết định hai việc:
1. **deepBlue là chủ đề mặc định của app.** Theme được dựng bằng `flex_color_scheme`. Màu Thu/Chi vẫn mang nghĩa riêng (FR-25, Story 13.1), không phụ thuộc chủ đề.
2. **Thêm tính năng chọn chủ đề màu trong Cài đặt.** Có đúng **5 chủ đề miễn phí**: deepBlue (mặc định), bigStone, money, indigoM3, sakura. Các chủ đề còn lại **cần Gói trả phí**. Trước khi bán Gói (P3), các chủ đề trả phí hiện khoá kèm nhãn "Premium · sắp có".

Đã kiểm tra kỹ thuật: `flex_color_scheme` 9.0.0 phụ thuộc `material_ui ^1.0.0`, chính là package Material mà app đang dùng. Màn Sổ dựng bằng nó render đúng.

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1. Hiểu nguyên nhân và bối cảnh | [x] | Yêu cầu mới của chủ sản phẩm, không phải lỗi; có bằng chứng mockup |
| 2. Ảnh hưởng tới epic | [x] | Thêm Story 1.11 vào Epic 1. Epic 13 (Story 13.1) và Epic 6+ giữ nguyên |
| 3. Xung đột tài liệu | [!] | PRD FR-25 và §5, DESIGN.md (frontmatter màu, Brand & Style, Độ tương phản), spine (Stack, AD-3, bản đồ năng lực, Deferred), EXPERIENCE S34 |
| 4. Hướng xử lý | [x] | Điều chỉnh trực tiếp: thêm một story, không rollback, không cắt MVP |
| 5. Thành phần của đề xuất | [x] | Mục 4 bên dưới |
| 6. Duyệt và bàn giao | [x] | Chủ sản phẩm duyệt kiểu batch; bàn giao cho pipeline (Developer) |

### Ảnh hưởng tới epic và story

- **Epic 1** mở lại để thêm **Story 1.11**. Epic 1 đã có hệ thiết kế (Story 1.3) và Cài đặt › Hiển thị (Story 1.7), nên story mới thuộc về đây. Chạy bằng `tool/automation/run_epic.sh 1 --batch` **ngay sau Epic 6**, như chủ sản phẩm chọn.
- **Story 1.3 (đã xong):** không sửa lại. Story 1.11 thay phần màu thương hiệu và màu nền của nó: các màu này nay do `flex_color_scheme` sinh ra, không còn là token hex cố định. Những yêu cầu khác của 1.3 vẫn giữ: token typography, spacing, radius, elevation, focus ring, giảm chuyển động, golden.
- **Story 1.7 (đã xong):** chế độ Sáng / Tối / Theo hệ thống vẫn độc lập với chủ đề.
- **Story 13.1 (chưa làm):** màu Thu/Chi giữ nguyên quy tắc. Bộ cặp màu phải đạt độ tương phản trên nền của mọi chủ đề chọn được (thêm vào AC).
- **Epic P3 (Gói, FR-33/FR-34):** chưa có trong `epics.md`. Khi viết các epic P3, quy tắc mở khoá chủ đề trả phí đi cùng mô hình entitlement (spine, Deferred).

### Xung đột tài liệu

- **PRD:** FR-25 mới chỉ nói "chọn giao diện sáng/tối". §5 chưa có dòng nào cho chủ đề màu. §9.1 ghi giả định "không áp giới hạn Gói ở P1"; khoá chủ đề trả phí là **ngoại lệ có chủ đích** của chủ sản phẩm. Khoá này chỉ chặn chọn chủ đề, không giới hạn tính năng sổ nào, và chưa có cách mở khoá cho đến P3.
- **DESIGN.md:** frontmatter màu là "chủ đề A" với 41 token sáng và 41 token tối. Đoạn "Jade là màu thương hiệu duy nhất", bảng độ tương phản và quy tắc "không suy ra màu tối bằng code" đều xung đột với việc dùng `flex_color_scheme`.
- **Spine:** Stack chưa có `flex_color_scheme`. AD-3 liệt kê dữ liệu của từng người dùng nhưng chưa có chủ đề màu. Bản đồ năng lực chưa có dòng cho chủ đề màu.
- **EXPERIENCE.md:** S34 › Hiển thị chưa có mục "Chủ đề màu".

### Ảnh hưởng kỹ thuật

- Thêm dependency `flex_color_scheme: 9.0.0` (ghim đúng phiên bản như các package khác).
- Viết lại `lib/presentation/theme/app_theme.dart` và phần màu của `design_tokens.dart` / `app_colors.dart`, giữ các token mang nghĩa (Thu, Chi, Chuyển khoản, chờ đồng bộ, biểu đồ).
- Thêm field `theme_scheme` trong `users/{uid}`; Rules cho phép chính người dùng ghi field này. Cần test Rules.
- Cập nhật **toàn bộ golden** (Windows và Linux), vì màu của mọi màn hình đổi.
- Không động tới sổ, `LedgerWriter`, Functions hay dữ liệu Firestore của Hộ.

## 3. Hướng xử lý đề xuất

**Điều chỉnh trực tiếp:** thêm Story 1.11 vào Epic 1 và sửa tài liệu theo mục 4.

- **Lý do:** thay đổi chỉ nằm ở tầng trình bày và một field cài đặt của người dùng. Nó không chạm mô hình dữ liệu sổ. `flex_color_scheme` dùng chung package `material_ui` nên không phải đổi bộ widget.
- **Công sức:** khoảng một story cỡ vừa. Phần lớn là cập nhật golden và kiểm tra độ tương phản.
- **Rủi ro:** thấp đến vừa.
  - Golden của mọi màn hình đổi, nên phải sinh lại cả Windows lẫn Linux.
  - Một số chủ đề của thư viện có thể không đạt ngưỡng tương phản với màu Thu/Chi. Test sẽ loại những chủ đề đó khỏi danh sách được chọn.
- **Lịch:** chạy ngay sau Epic 6, trước Epic 7, không lùi mốc P1.
- **Hình dạng component và animation:** ghi nhận, nhưng **không mở rộng phạm vi** của đề xuất này.
  - Story 1.11 chỉ đặt các tham số dạng của `flex_color_scheme` (bo góc, viền) về đúng token radius hiện có của DESIGN.md.
  - Đổi hình dạng hay thêm animation là một đề xuất UX riêng, sau này.

## 4. Chi tiết thay đổi

### 4.1 Stories (`epics.md`)

**Epic 1 — dòng FRs và Kiến trúc**

OLD:
```
**FRs:** FR-1, FR-21, FR-36, FR-43, FR-44, FR-45 · ...
```
NEW:
```
**FRs:** FR-1, FR-21, FR-25 (chủ đề màu), FR-36, FR-43, FR-44, FR-45 · ...
```
Lý do: Story 1.11 hiện thực phần chủ đề màu của FR-25.

**Story mới: Story 1.11, chèn sau Story 1.10**

```
### Story 1.11: Chủ đề màu deepBlue mặc định và bộ chọn chủ đề

As a Người dùng,
I want app mặc định dùng chủ đề navy deepBlue và tôi chọn được chủ đề màu khác trong Cài đặt,
So that app trông chuyên nghiệp, dễ chịu và hợp gu của tôi.

**Acceptance Criteria:**

**Given** `flex_color_scheme` 9.0.0 (ghim đúng phiên bản, dùng chung `material_ui`)
**When** dựng theme sáng và tối
**Then** `ThemeData` được tạo bằng `FlexThemeData.light`/`dark` từ `FlexScheme` của chủ đề đang chọn, mặc định `FlexScheme.deepBlue`; mọi tham số của `flex_color_scheme` (surface mode, blend level, sub-theme) nằm ở một chỗ trong `lib/presentation/theme/` và dùng chung cho mọi chủ đề; bo góc và viền theo token radius của DESIGN.md (FR-25, DESIGN §Chủ đề màu)
**And** các token mang nghĩa (Thu, Chi, Chuyển khoản, chờ đồng bộ, biểu đồ, lỗi) vẫn lấy từ file token, không đổi theo chủ đề; màu thương hiệu và màu nền lấy từ `ColorScheme` của chủ đề, không còn mã hex riêng

**Given** danh sách chủ đề app cho chọn
**When** chạy test độ tương phản
**Then** với mỗi chủ đề, ở cả sáng lẫn tối, mọi cặp bắt buộc ở DESIGN §Độ tương phản đều đạt ngưỡng, kể cả chữ Thu/Chi trên `surface` và `surface-container-lowest`; chủ đề không đạt thì không có trong danh sách (UX-DR14–UX-DR18)
**And** 5 chủ đề miễn phí (deepBlue, bigStone, money, indigoM3, sakura) bắt buộc phải đạt; nếu một chủ đề không đạt thì dừng story ở trạng thái blocked và báo chủ sản phẩm, không tự thay chủ đề khác

**Given** Cài đặt › Hiển thị (S34)
**When** mở "Chủ đề màu"
**Then** thấy lưới chủ đề, mỗi ô có tên và mẫu màu ở chế độ đang dùng; deepBlue có nhãn "Mặc định"; chủ đề đang dùng có dấu chọn; 5 chủ đề miễn phí xếp đầu; tên và nhãn đi qua ARB (`vi`, `en`) (FR-25, FR-43)
**And** chọn một chủ đề miễn phí thì app đổi ngay, không tải lại, có chuyển màu mượt (tắt khi hệ thống bật giảm chuyển động, UX-DR13)

**Given** một chủ đề trả phí
**When** Người dùng chưa có quyền Gói trả phí
**Then** ô hiện khoá và nhãn "Premium · sắp có"; chạm vào mở sheet giải thích chủ đề này thuộc Gói trả phí, sẽ có sau; không có nút mua, không đổi chủ đề (FR-25, FR-33)
**And** quyền dùng chủ đề trả phí đi qua một port `ThemeEntitlement` trong `domain/`; ở P1–P2, adapter luôn trả "Miễn phí" vì chưa bán Gói; adapter P3 đọc `households/{hid}/server/plan` theo mô hình entitlement P3 (AD-5, AD-6, spine Deferred)

**Given** Người dùng đổi chủ đề
**When** lưu
**Then** lưu tên `FlexScheme` vào `users/{uid}.theme_scheme`; thiết bị khác của Người dùng đổi theo khi đồng bộ; không đổi chủ đề của Thành viên khác (AD-3, FR-25)
**And** Rules cho chính người dùng ghi field này với giá trị là chuỗi ngắn; có test Rules

**Given** `theme_scheme` là chủ đề trả phí mà Người dùng không còn quyền dùng, hoặc là tên app không biết (bản app khác, chủ đề đã bỏ)
**When** dựng theme
**Then** app hiện deepBlue nhưng không xoá lựa chọn đã lưu, để có quyền lại thì chủ đề cũ quay về

**Given** chế độ Sáng / Tối / Theo hệ thống (Story 1.7) và màu Thu/Chi (Story 13.1)
**When** đổi chủ đề
**Then** hai cài đặt này giữ nguyên và áp lên chủ đề mới

**Given** mọi màn hình đã có
**When** chạy golden
**Then** golden được sinh lại với deepBlue ở sáng, tối, cỡ chữ 100% và 200% (Windows và Linux); có thêm golden cho màn "Chủ đề màu" và sheet "Premium · sắp có"
```

**Story 13.1 — thêm một AC**

OLD:
```
**And** bộ cặp màu cụ thể được dựng và kiểm độ tương phản bằng test trong story này
```
NEW:
```
**And** bộ cặp màu cụ thể được dựng và kiểm độ tương phản bằng test trong story này, trên nền của mọi chủ đề chọn được (Story 1.11)
```
Lý do: nền nay đổi theo chủ đề.

### 4.2 PRD (`prd.md`)

**FR-25 — thêm một gạch đầu dòng sau "Mỗi Người dùng đổi được màu hiển thị Thu và Chi…"**

NEW:
```
- Mỗi Người dùng chọn được chủ đề màu của app trong Cài đặt; mặc định là chủ đề navy deepBlue. Có 5 chủ đề miễn phí (deepBlue, bigStone, money, indigoM3, sakura); các chủ đề còn lại cần Gói trả phí (§5). Trước khi bán Gói trả phí (P3), các chủ đề trả phí hiện khoá với nhãn "sắp có". Chủ đề không đổi màu Thu/Chi và không đổi chế độ sáng/tối. (Quyết định của chủ sản phẩm, 05/12/2026; không có trong Money Manager.) `[ASSUMPTION: theo từng Người dùng]`
```

**§5 — thêm một dòng vào bảng, sau dòng "Đa tiền tệ (FR-11)"**

NEW:
```
| Chủ đề màu (FR-25) | 5 chủ đề | Mọi chủ đề | Mọi chủ đề |
```

**§9.1 P1 — thêm vào cuối gạch "Tính năng"**

NEW:
```
Ngoại lệ có chủ đích: chủ đề màu trả phí (FR-25) đã hiện khoá từ P1, chưa mở được cho đến P3 (quyết định của chủ sản phẩm, 05/12/2026).
```

### 4.3 Kiến trúc (`ARCHITECTURE-SPINE.md`)

- **Stack:** thêm `flex_color_scheme 9.0.0` (dựng `ThemeData` từ `FlexScheme`; phụ thuộc `material_ui`, chỉ dùng trong `presentation/theme/`).
- **AD-3**, danh sách dữ liệu chỉ của một người dùng ở `users/{uid}/…`: thêm "chủ đề màu".
- **Bản đồ năng lực:** thêm dòng `Chủ đề màu (FR-25) | presentation/theme + users/{uid}.theme_scheme + port ThemeEntitlement (adapter P1–P2 luôn Miễn phí) | AD-1, AD-3; P3: AD-5, AD-6`.
- **Deferred**, dòng mô hình entitlement: thêm "quyền dùng chủ đề màu trả phí của một Người dùng khi Gói áp cho Hộ" `[ASSUMPTION: mặc định là Hộ đang mở có Gói trả phí; chốt cùng mô hình entitlement P3]`.

### 4.4 UX

**DESIGN.md**
- Frontmatter `description`: "theo chủ đề màu A" → "chủ đề màu mặc định deepBlue (flex_color_scheme), từ 2026-12-05".
- Comment đầu khối `colors`: ghi rằng từ 2026-12-05 các khoá thương hiệu và nền (`primary*`, `secondary`, `surface*`, `on-surface*`, `outline*`, `inverse-*`) **lấy từ `ColorScheme` của chủ đề** (`flex_color_scheme`, mặc định `FlexScheme.deepBlue`). Giá trị hex ở đây là của chủ đề A cũ, chỉ để tham khảo cho đến khi Story 1.11 xong. Các khoá mang nghĩa (`income*`, `expense*`, `transfer`, `pending*`, `error*`, `chart-*`) vẫn là nguồn chuẩn.
- Thêm mục **"Chủ đề màu"** sau `## Colors`:
  - deepBlue là mặc định (primary `#223A5E`, tối `#748BAC`).
  - 5 chủ đề miễn phí; chủ đề trả phí có khoá và nhãn "Premium · sắp có".
  - Mọi chủ đề dùng chung tham số dạng; bo góc theo token radius.
  - Màu mang nghĩa không đổi theo chủ đề.
  - Mọi chủ đề chọn được phải đạt bảng Độ tương phản ở cả sáng lẫn tối.
  - Quy tắc "không suy ra màu tối bằng code" không áp cho màu của chủ đề (thư viện sinh cả hai chế độ), vẫn áp cho token mang nghĩa.
- `## Colors`, đoạn "Jade … màu thương hiệu duy nhất": thêm ghi chú rằng từ 2026-12-05 màu thương hiệu là `primary` của chủ đề đang chọn (mặc định navy deepBlue), các vai trò dùng màu giữ nguyên.
- `### Độ tương phản`: thêm ghi chú rằng bảng là danh sách cặp bắt buộc; giá trị đo của chủ đề A không còn là kết quả hiện hành; Story 1.11 đo lại bằng test cho từng chủ đề.

**EXPERIENCE.md**
- Nội dung S34, nhóm Hiển thị: "sáng/tối, màu Thu/Chi, …" → "sáng/tối, **chủ đề màu**, màu Thu/Chi, …".

## 5. Bàn giao

- **Phân loại:** Moderate. Thêm story, sửa tài liệu và thứ tự backlog; không phải lên kế hoạch lại từ đầu.
- **Người nhận:**
  - Developer: pipeline `run_epic.sh 1 --batch` chạy Story 1.11 sau Epic 6.
  - Chủ sản phẩm: duyệt PR tài liệu.
  - PM/Architect: khi viết các epic P3, chốt quy tắc entitlement cho chủ đề màu.
- **Việc của correct-course (trong PR tài liệu này):**
  - Sửa `epics.md`, `prd.md`, `ARCHITECTURE-SPINE.md`, `DESIGN.md`, `EXPERIENCE.md` theo mục 4.
  - Chạy lại `bmad-sprint-planning` để `sprint-status.yaml` có khoá `1-11-…` và Epic 1 trở về `in-progress`.
- **Tiêu chí thành công:**
  - App mặc định là deepBlue ở cả sáng lẫn tối.
  - Chọn được 5 chủ đề miễn phí; chủ đề trả phí hiện khoá "sắp có".
  - Lựa chọn đồng bộ theo Người dùng.
  - Test độ tương phản pass cho mọi chủ đề trong danh sách.
  - Golden Windows và Linux được sinh lại, CI xanh.
- **Ngoài phạm vi (ghi nhận để làm sau):**
  - Đổi hình dạng component.
  - Thêm animation.
  - Hai việc này cần một đề xuất UX riêng.
