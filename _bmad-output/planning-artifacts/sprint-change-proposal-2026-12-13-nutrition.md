# Sprint Change Proposal — Ăn uống (thực đơn, kcal, đi chợ và giảm cân của cả nhà)

- **Ngày:** 13/12/2026
- **Người yêu cầu:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch, không tương tác (bmad-correct-course, headless)
- **Trạng thái:** Vuong chốt thêm Q-NUT-2 và Q-NUT-6 ngày 13/12/2026 (§7, đã áp dụng). Đã áp dụng vào PRD, spine, EXPERIENCE.md, DESIGN.md, epics.md, sprint-status.yaml, AGENTS.md và `docs/nutrition-excel-format.md` trên nhánh `docs/nutrition-plan`. Ba quyết định Vuong đưa ngày 13/12/2026 (§1) coi là đã duyệt; mọi điều khác mang `[ASSUMPTION]` và nằm ở §6, chờ Vuong (không chặn pipeline).
- **Phân loại:** Moderate–Major — module mới thêm FR-72…FR-79, UJ-8, CR-12, AD-35, AD-36, S61–S70, UX-DR510–UX-DR530 và ba epic (21, 22, 23; 17 story). Không đổi phạm vi epic nào khác; đổi thứ tự: Story 9.5 và Epic 20 lùi sau Epic 23.

### Đánh số

Lấy số kế tiếp sau mức cao nhất trên `origin/main` và các nhánh tài liệu đang mở (`docs/epic-20-polish`, `docs/free-plan-ads`, `docs/mm-backup-import`, `docs/party-book`, `docs/ux-review`, `auto/epic-16`), để gộp không đụng số:

| Loại | Cao nhất đang dùng | Số mới |
|---|---|---|
| FR | FR-71 (`docs/free-plan-ads`) | FR-72…FR-79 |
| AD | AD-34 (`docs/free-plan-ads`) | AD-35, AD-36 |
| S (bề mặt) | S60 (`docs/free-plan-ads`) | S61…S70 |
| UX-DR | UX-DR507 (`docs/epic-20-polish`) | UX-DR510…UX-DR530 (UX-DR508–509 để trống làm đệm) |
| UX-Q | UX-Q35 (`docs/free-plan-ads`) | UX-Q36…UX-Q39 |
| CR | CR-11 (`docs/free-plan-ads`) | CR-12 |
| UJ | UJ-7 | UJ-8 |
| Epic | 16 (main), 17–18 (PR mở), 19 (xong), 20 (`docs/epic-20-polish`) | 21, 22, 23 |
| Câu hỏi PRD | — | Q-NUT-1…Q-NUT-7 |

Khi gộp, nếu một nhánh khác đã lấy số nào ở trên trước thì đánh lại số ở nhánh này (như Epic 15 đã làm ngày 11/12).

## 1. Tóm tắt vấn đề

**Nguồn:** yêu cầu mới của Vuong (13/12/2026). Gia đình đang quản lý ăn uống và giảm cân bằng một file Excel (sheet Thực phẩm, Thực đơn và Hồ sơ cho từng người, Tổng quan, Đi chợ, biểu đồ). Vuong muốn đưa vào OurMoney một module với năm phần:

- **Hôm nay:** xem hôm nay, mai hoặc ngày bất kỳ: bữa, món, lượng của cả nhà và từng người; chạm món để đánh dấu ✔ đã ăn / ✖ không ăn, đổi lượng, thêm món ngoài kế hoạch; kcal và protein mỗi ngày từng người so với mục tiêu ngày và tuần.
- **Đi chợ:** chọn khoảng ("Tối nay + Sáng·Trưa·Phụ mai", "Cả ngày", "Cuối tuần", hoặc từ bữa X tới bữa Y); nguyên liệu cả nhà gộp và nhóm lại; dấu "đã mua" hiện ngay trên máy người kia; gửi danh sách qua Zalo.
- **Cá nhân:** mục tiêu calo ngày và tuần, protein, thâm hụt calo, bảng 7 tuần, cân nặng và biểu đồ so với kế hoạch.
- **AI Plan:** AI gợi ý thực đơn 1–7 ngày theo mục tiêu từng người; xem trước rồi áp dụng.
- **Gia đình:** mời bằng link hoặc mã, mỗi người sửa hoặc chỉ xem, đăng nhập nhiều máy, đồng bộ thời gian thực. Chạy tốt trên điện thoại, Galaxy Fold, iPad, máy tính. Nhập dữ liệu Excel đang có để cả nhà dùng ngay ở P1.

**Quyết định của Vuong (13/12/2026):**

1. Ba epic này chạy **ngay sau Epic 16**, trước Story 9.5 và Epic 20.
2. **AI Plan đi qua MCP + claude.ai**, dùng lại Epic 14: function `mcp`, token/OAuth, đề xuất chờ trong vùng riêng của Thành viên và xác nhận trong app như S42. App không gọi API mô hình AI, không có API key.
3. **Riêng tư:** cả Hộ thấy thực đơn, kcal, mục tiêu và cân nặng của mọi người; quyền sửa theo Vai trò. Analytics, log và báo lỗi không mang tên món, cân nặng, kcal hay ghi chú. Dữ liệu sức khoẻ là dữ liệu cá nhân nhạy cảm theo pháp luật Việt Nam (Nghị định 13/2023, nay là Luật 91/2025/QH15 và Nghị định 356/2025/NĐ-CP), nên có bước đồng ý rõ khi Hộ bật module và khi lập hồ sơ cho một người; câu chữ pháp lý là `[ASSUMPTION]`, cần xem pháp lý trước khi mở cho người ngoài gia đình.

**Hướng giải (chi tiết ở §4):**

- **Không phải dữ liệu sổ.** Năm collection mới ở phần chung của Hộ với cổng ghi `NutritionWriter` và kho `NutritionStore` riêng (Ports & Adapters, offline-first, UUID v7, `edited_at`/`server_updated_at`, xoá mềm). Không đi qua `LedgerStore`/`LedgerWriter`, không vào Số dư hay Báo cáo.
- **Công thức là hàm thuần.** BMR, TDEE, mục tiêu, tổng ngày, trạng thái ngày, thâm hụt, cân kế hoạch, bảng tuần, danh sách đi chợ đều tính trong `lib/domain/nutrition/`, đúng công thức file Excel, có vector test dùng chung với bản TypeScript cho MCP. Không lưu giá trị suy ra nào.
- **Dùng lại, không làm lại.** "Gia đình" là Hộ, Lời mời, Vai trò, đăng nhập nhiều máy sẵn có ("sửa" = Chủ hộ/Người ghi, "chỉ xem" = Người xem). Responsive dùng ba lớp cửa sổ và component Calm Layers. AI dùng máy chủ MCP và hộp Đề xuất của Epic 14 với loại đề xuất mới `meal_plan`. Zalo là chữ thuần qua bảng chia sẻ (`share_plus`), Web Share API hoặc bộ nhớ tạm; không SDK Zalo. Nhập Excel dùng `xlsx_reader` và bộ máy hoàn tác của Epic 9.
- **Bật/tắt theo Hộ**, mặc định tắt; lối vào là mục "Ăn uống" trong hub "Hộ và Cài đặt" và thẻ "Hôm nay ăn gì" trên Home; bên trong có ba tab Hôm nay · Đi chợ · Cá nhân; không thêm ô thứ sáu ở thanh dưới `[ASSUMPTION]`.
- **File Excel thật không bao giờ vào repo.** Bộ nhập tìm sheet người theo mẫu tên, không cố định tên ai; test dùng workbook giả do script sinh ("Người A", "Người B"). Cấu trúc file ghi ở `docs/nutrition-excel-format.md`.

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story kích hoạt | [x] | Không có; yêu cầu mới của chủ sản phẩm |
| 1.2 Vấn đề cốt lõi | [x] | Gia đình quản lý ăn uống và giảm cân bằng file Excel riêng, không đồng bộ giữa hai người, không đánh dấu nhanh trên điện thoại |
| 1.3 Bằng chứng | [x] | Yêu cầu của Vuong ngày 13/12 (§1); cấu trúc file Excel thật (chỉ xem cấu trúc, không chép số liệu) ở `docs/nutrition-excel-format.md` |
| 2.1 Epic hiện tại (16, đang chạy trên `auto/epic-16`) | [x] | Không đổi phạm vi Epic 16 |
| 2.2 Thay đổi cấp epic | [x] | Thêm Epic 21, 22, 23 |
| 2.3 Epic tương lai | [!] | Story 9.5 và Epic 20 lùi sau Epic 23 (Vuong quyết). Epic 14 (MCP) đã xong: Epic 23 thêm công cụ và loại đề xuất, không sửa AC cũ. Story 5.2 (JSON) và 9.4 (hoàn tác) đã xong: Story 23.4 và 21.6 mở rộng chúng. Story 9.5 khi chạy sau không cần nhập phần Ăn uống của JSON (ngoài phạm vi). |
| 2.4 Epic mới | [x] | Epic 21 (8 story), 22 (4), 23 (5) = 17 story |
| 2.5 Thứ tự epic | [x] | 16 → 21 → 22 → 23 → 9.5 → 20. Chỉ dựa vào Epic 1–5, 9, 14, 19 đã xong |
| 3.1 PRD | [!] | §0, §2.1, §2.3 (UJ-8), §3, §4.19 mới (FR-72…FR-79 + NFR riêng), §7 (đoạn dữ liệu sức khoẻ, CR-12), §8, §9.1, §12 (Q-NUT-1…7), §13 |
| 3.2 Kiến trúc | [!] | AD-35, AD-36 mới; sửa nhỏ AD-5, AD-6, AD-7, AD-11, AD-15, AD-24, AD-25, AD-26; `binds`, tên tính năng `nutrition`, đường dẫn Firestore, ER, cây mã, Capability map, Deferred |
| 3.3 UX | [!] | EXPERIENCE: hub, thẻ Home, S61–S70, §Ăn uống, UJ-8, Responsive, UX-Q36…39, Sổ giả định. DESIGN: chỉ **thêm** 9 component mới (frontmatter + văn xuôi), không đổi token hay component có sẵn |
| 3.4 Tài liệu khác | [!] | AGENTS.md (thuật ngữ, quy tắc Analytics, AD-35/36 trước khi sửa, file Excel thật); `docs/nutrition-excel-format.md` mới; `docs/mcp.md` và `web/privacy/index.html` sửa trong Story 23.2, 23.4 |
| 4.1 Điều chỉnh trực tiếp | [x] | Khả thi, chọn |
| 4.2 Rollback | [N/A] | Không có gì cần hoàn tác |
| 4.3 Xem lại MVP | [x] | P1 thêm FR-72…FR-79 (Vuong quyết); không bỏ gì |
| 5.x Thành phần đề xuất | [x] | §4 |
| 6.x Rà cuối | [x] | YAML DESIGN và sprint-status hợp lệ; `sprint_plan.py validate` qua; không có tên người thật trong tài liệu |

### Epic

- **Epic 21 (mới):** nền móng (lõi, kho, Rules, đồng ý), hồ sơ và mục tiêu, Thực phẩm, nhập Excel, Hôm nay, đánh dấu. Xong Epic 21 là gia đình dùng được hằng ngày thay file Excel.
- **Epic 22 (mới):** Đi chợ (khoảng bữa, dấu Đã mua dùng chung, gửi Zalo), cân nặng và biểu đồ, thâm hụt và bảng 7 tuần.
- **Epic 23 (mới):** công cụ MCP đọc và đề xuất, xem trước và áp dụng thực đơn AI, quyền dữ liệu sức khoẻ (xoá hẳn, rời Hộ, JSON, chính sách), rà responsive, hiệu năng, automation.
- **Epic 1–19:** không đổi AC. **Story 9.5, Epic 20:** lùi sau Epic 23, không đổi nội dung.

### Tài liệu

- **PRD:** §0 đánh số FR tới FR-79; §2.1 việc cần làm "Sức khoẻ / gia đình"; §2.3 UJ-8 "Minh và Lan cùng giảm cân"; §3 bốn thuật ngữ; §4.19 Ăn uống (FR-72…FR-79 + NFR riêng); §7 đoạn dữ liệu sức khoẻ và CR-12; §8 một dòng Non-Goal (không phải app y tế); §9.1 thêm FR-72…FR-79, CR-12; §12 Q-NUT-1…Q-NUT-7; §13 nhóm giả định "Ăn uống".
- **Spine:** AD-35, AD-36 mới; AD-5 thêm `purgeNutritionProfile`; AD-6 `settings/nutrition`; AD-7 hai chỗ UUID v5; AD-11, AD-15, AD-24, AD-25, AD-26 sửa một câu mỗi nơi.
- **EXPERIENCE.md:** hub (Ăn uống sau Đám tiệc), thẻ Home, S61–S70 trong bảng bề mặt, mục §Ăn uống, UJ-8, Responsive, UX-Q36…UX-Q39, một dòng Sổ giả định.
- **DESIGN.md:** 9 component mới `meals-today-card`, `intake-card`, `intake-status-tag`, `meal-item-row`, `food-row`, `shopping-row`, `nutrition-week-table`, `weight-chart`, `meal-plan-preview`, chỉ trỏ token có sẵn; nhóm văn xuôi "Ăn uống (S61–S70)". Không đổi `colors` hay token nào (test Flutter đọc frontmatter).
- **epics.md:** FR-72…FR-79, UJ-8, CR-12 vào Requirements Inventory; mục Additional Requirements "Ăn uống"; Capability map; UX-DR510…UX-DR530; UX-Q36…39; P1 scope; FR Coverage Map; Epic List; Epic 21–23 đủ AC.
- **sprint-status.yaml:** `epic-21`…`epic-23` và 17 story `backlog`, ba `retrospective: optional`, sinh bằng `sprint_plan.py generate`; 164 mục cũ giữ nguyên trạng thái.

### Kỹ thuật

- **Firestore:** `nutrition_foods`, `nutrition_profiles`, `nutrition_plan_items`, `nutrition_weights`, `nutrition_shopping_ticks`, `settings/nutrition`; Rules mới có test cho từng điều kiện; một chỉ mục cho `list_meal_plan`.
- **Functions:** `recordConsent` thêm hai mục đích; Command mới `purgeNutritionProfile`; `removeMember`, `leaveHousehold`, `deleteAccount` dọn hồ sơ gắn người đi; công cụ MCP mới trong `functions/src/mcp/`; `functions/src/nutrition/energy_plan.ts`. Không Function HTTP mới, không secret mới.
- **App:** `lib/domain/nutrition/`, `lib/data/firestore/nutrition/`, `lib/data/memory/`, `lib/presentation/nutrition/`, mở rộng `import_export`, `home`, `proposals`, `household` (hub), router, ARB `vi`/`en`.
- **Gói phụ thuộc:** không thêm; `share_plus`, `file_picker`, bộ đọc `.xlsx` đã có.
- **Test:** unit (công thức, vector JSON chung Dart/TS), contract (`memory/` + Emulator), Rules, Functions (Emulator), widget, golden (Windows; Linux ở bước QA), `integration_test` với `takeScreenshot`. Chỉ Emulator hoặc mock; không `dev`/`prod`, không claude.ai thật, không file Excel thật.

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp (Direct Adjustment):** thêm FR, AD-35, AD-36 và ba epic sau Epic 16; không rollback, không bỏ phạm vi.

- **Lý do:** module đứng trên các lớp đã có (Hộ, Vai trò, đồng bộ AD-21, giao thức ghi AD-12, nhập file AD-25, MCP AD-26, Calm Layers). Tách khỏi sổ nên không chạm bất biến nào của Số dư, Báo cáo hay Quỹ riêng.
- **Công sức:** vừa–lớn, 17 story. Phần tốn nhất: 21.2 (Rules, sync, contract test), 21.6 (bộ đọc file, ghép người, chống trùng), 21.7 (Hôm nay gộp Cả nhà, hiệu năng), 22.4 (bảng tuần), 23.2–23.3 (MCP và xem trước).
- **Ảnh hưởng tiến độ P1:** khoảng **2 ngày** chạy pipeline không người trông (`run_epic.sh 21 --batch`, rồi 22, 23), cộng thời gian Vuong duyệt PR. Story 9.5 và Epic 20 lùi lại tương ứng; mốc phát hành P1 lùi khoảng 2 ngày. Không epic nào khác đổi.
- **Rủi ro:**
  - Công thức lệch file Excel → vector test viết tay từ công thức PRD; Vuong so vài con số với file thật sau Epic 21 (không trong story nào, không cần mở file thật trong pipeline).
  - Rò dữ liệu sức khoẻ → `toString` che trường, test quét Analytics/log (23.4), AGENTS.md mở rộng quy tắc.
  - Lộ file thật → `local/` đã gitignore; story chỉ dùng fixture giả; AGENTS.md có quy tắc riêng.
  - Đồng bộ không có outbox → chấp nhận cho dữ liệu không phải tiền; Firestore SDK tự gửi lại `[ASSUMPTION]`.
  - Nhiều dữ liệu theo năm → tải toàn bộ, test hiệu năng 35.000 món ở 21.7, 23.5; Deferred ghi đường lui (cửa sổ tải).
  - Đụng số với nhánh khác khi gộp → bảng đánh số ở đầu tài liệu.

## 4. Đề xuất sửa chi tiết (đã áp dụng)

Mọi thay đổi đã ghi trực tiếp vào tài liệu trên nhánh `docs/nutrition-plan`; phần dưới tóm tắt để duyệt.

### 4.1 PRD — `prds/prd-our-money-management-2026-11-24/prd.md`

- **§4.19 Ăn uống (mới):** FR-72 Bật Ăn uống cho Hộ và đồng ý · FR-73 Hồ sơ ăn uống và mục tiêu (mọi công thức của file Excel) · FR-74 Thực phẩm · FR-75 Thực đơn và Hôm nay · FR-76 Đi chợ · FR-77 Cân nặng, thâm hụt và bảng 7 tuần · FR-78 Nhập file Excel Ăn uống · FR-79 Thực đơn từ AI qua MCP · NFR riêng (≤ 1 giây với 35.000 món; không dữ liệu Ăn uống trong Analytics/log; công thức khớp file Excel; test chỉ dùng file giả).
- **§0:** `FR-1 tới FR-68` → `FR-1 tới FR-79 (FR-69…FR-71 do các PR đang mở dùng; …)`.
- **§2.1:** thêm việc cần làm "Sức khoẻ / gia đình". **§2.3:** UJ-8 "Minh và Lan cùng giảm cân". **§3:** Ăn uống, Hồ sơ ăn uống, Thực phẩm, Thực đơn.
- **§7:** đoạn dữ liệu sức khoẻ (bảy biện pháp) và **CR-12** trong bảng CR. **§8:** Ăn uống không phải app y tế.
- **§9.1:** `…FR-66…FR-68 (…)` → thêm `FR-72…FR-79 (Ăn uống, Epic 21–23 ngay sau Epic 16, trước Story 9.5 và Epic 20 — Vuong quyết định 13/12/2026 …)`; `CR-10` → `CR-10, CR-12 (đồng ý và bằng chứng)`.
- **§12:** Q-NUT-1…Q-NUT-7. **§13:** nhóm "Ăn uống".

### 4.2 Kiến trúc — `ARCHITECTURE-SPINE.md`

- **AD-35 (mới) — Ăn uống: dữ liệu ngoài sổ, kho và cổng ghi riêng, công thức là hàm thuần:** năm collection và trường, `settings/nutrition`; `NutritionWriter` (AD-12, không outbox, không Lịch sử sửa); `NutritionStore` (AD-21, tải toàn bộ); hàm thuần trong `domain/nutrition/` và vector chung; Rules (đọc: Thành viên; ghi: Chủ hộ, Người ghi; kiểm kiểu, khoảng, `consent_id` tồn tại); đồng ý (`recordConsent` `nutrition`, `nutrition_profile`); xoá hẳn (`purgeNutritionProfile`, dọn khi rời Hộ); nhập Excel (UUID v5, `import_batch_id`); dữ liệu đi ra.
- **AD-36 (mới) — Thực đơn từ AI qua MCP:** cổng `enabled` + `ai_enabled`; `list_foods`, `list_meal_profiles` (mục tiêu tính bằng `energy_plan.ts`), `list_meal_plan`, `propose_meal_plan` (1–7 ngày, ≤ 60 món, `action: meal_plan`); áp dụng chỉ trong app qua `NutritionWriter`, món UUID v5 `(proposal_id, chỉ số)`, `replace` chỉ thay món chưa đánh dấu.
- **Sửa nhỏ:** AD-5 (Binds FR-72, CR-12; Command `purgeNutritionProfile`), AD-6 (`settings/{…|nutrition}`; bất biến AD-35), AD-7 (UUID v5 cho dấu Đã mua và món từ AI), AD-11 (giá trị Ăn uống luôn tính), AD-15 (dữ liệu Ăn uống không đi ra), AD-24 (hai mục đích đồng ý), AD-25 (Binds FR-78), AD-26 (trỏ AD-36). `binds`, `updated`, tên tính năng `nutrition`, đường dẫn Firestore, ER, cây mã, Capability map, Deferred (cửa sổ tải, outbox, Health Connect).

### 4.3 UX — `EXPERIENCE.md`, `DESIGN.md`

- **Lối vào:** hub `… Đám tiệc · Danh mục …` → `… Đám tiệc · Ăn uống · Danh mục …` (chỉ hiện khi bật; Chủ hộ luôn thấy để bật); thẻ "Hôm nay ăn gì" sau Period card ở Home.
- **Bề mặt mới:** S61 Hôm nay · S62 Sheet món · S63 Thêm món · S64 Thực phẩm · S65 Cá nhân · S66 Form Hồ sơ · S67 Đi chợ · S68 Thực đơn đề xuất từ AI · S69 Nhập Excel · S70 Cài đặt Ăn uống.
- **§Ăn uống (mới):** lối vào, khung module, từng màn, thông báo hồ sơ cho người được gắn, chữ "Gửi danh sách", quyền, offline, định dạng số, an toàn, cỡ màn (compact, medium = Galaxy Fold mở / iPad dọc, expanded = iPad ngang / máy tính).
- **UJ-8** bảy bước + ngoại lệ. **UX-Q36…UX-Q39.** Một dòng Sổ giả định.
- **DESIGN.md:** 9 component mới như §2, chỉ thêm; YAML kiểm bằng parser, mọi tham chiếu `{colors|typography|spacing|rounded|elevation|components}.*` trỏ tới mục có sẵn.

### 4.4 AGENTS.md và docs

- AGENTS.md: thuật ngữ (Ăn uống = meals, feature `nutrition`; Thực phẩm = food; Thực đơn = meal plan; Hồ sơ ăn uống = nutrition profile); quy tắc Analytics thêm dữ liệu Ăn uống; đọc AD-35, AD-36 trước khi sửa `lib/domain/nutrition/`, `lib/data/firestore/nutrition/`; pitfall "file Excel thật trong `local/fitness/` không bao giờ vào repo, fixture, test hay log".
- `docs/nutrition-excel-format.md` (mới): cấu trúc sheet, cột, nhãn, ánh xạ trạng thái và bữa; không tên, không số liệu thật.

### 4.5 Epic 21–23 — `epics.md`

| Story | Tiêu đề | Nội dung chính | Test |
|---|---|---|---|
| 21.1 | Lõi dữ liệu và công thức Ăn uống | entity, `energyPlan`, `itemNutrients`, `dayTotals`, `dayStatus`, `planWeightOn`; vector JSON; script sinh workbook giả | unit, vector |
| 21.2 | Kho Ăn uống, đồng bộ và Rules | `NutritionWriter`, `NutritionStore`, Rules, `recordConsent` hai mục đích, assert `deleteHousehold` | contract (memory + Emulator), Rules, Functions |
| 21.3 | Bật Ăn uống cho Hộ, đồng ý và lối vào | S70, màn đồng ý, mục hub, khung module ba tab | widget, golden, `integration_test` |
| 21.4 | Hồ sơ ăn uống và mục tiêu | S66 có đồng ý, thẻ Mục tiêu S65, chặng mới, thông báo người được gắn | unit provider, widget, golden, `integration_test` |
| 21.5 | Danh mục Thực phẩm | S64 danh sách, form, xoá mềm | unit, widget, golden, `integration_test` |
| 21.6 | Nhập file Excel của gia đình | bộ đọc theo mẫu tên sheet, ghép người, xem trước, UUID v5, hoàn tác | unit (fixture giả), widget, golden, `integration_test` |
| 21.7 | Hôm nay — thực đơn cả nhà và từng người | S61, `intake-card`, gộp Cả nhà, thẻ Home, ba cỡ màn, hiệu năng | unit provider, golden, `integration_test` |
| 21.8 | Đánh dấu đã ăn, đổi lượng và thêm món | icon trạng thái, S62, S63, chép ngày, xung đột hai máy | unit, widget, golden, `integration_test` (UJ-8 bước 1–3) |
| 22.1 | Danh sách đi chợ theo khoảng bữa | `mealRange`, `shoppingList`, S67 Theo nhóm / Theo bữa | unit, golden, `integration_test` |
| 22.2 | Dấu đã mua dùng chung và gửi qua Zalo | dấu UUID v5, bỏ hết dấu, chữ chia sẻ, Web Share / bộ nhớ tạm | unit, widget, `integration_test` hai máy |
| 22.3 | Nhật ký cân nặng và biểu đồ | sheet cân, nhãn so kế hoạch, `weight-chart` | unit, golden, `integration_test` |
| 22.4 | Thâm hụt calo và bảng 7 tuần | `weekTable`, thẻ Thâm hụt, `nutrition-week-table` | unit (vector), golden, `integration_test` (UJ-8 bước 6) |
| 23.1 | Công cụ MCP đọc dữ liệu Ăn uống | `energy_plan.ts`, công tắc AI, `list_foods`, `list_meal_profiles`, `list_meal_plan` | Node vector, Functions (Emulator) |
| 23.2 | Đề xuất thực đơn từ AI qua MCP | `propose_meal_plan`, giới hạn, `docs/mcp.md` + câu nhắc mẫu | Functions, Rules |
| 23.3 | Xem trước và áp dụng thực đơn AI | thẻ S42, dải S61, S68, áp dụng add/replace | unit, widget, golden, `integration_test` |
| 23.4 | Quyền với dữ liệu sức khoẻ Ăn uống | `purgeNutritionProfile`, dọn khi rời Hộ, JSON, chính sách web | Functions, test quét Analytics, golden, `integration_test` |
| 23.5 | Responsive, hiệu năng và automation cả module | Fold/iPad/máy tính, 200%, 35.000 món, semantics, UJ-8 đầu cuối | `layout_stress_test`, golden, hiệu năng, `integration_test` |

Mỗi story có AC Given/When/Then đủ trong `epics.md`, tự chứa, chạy được không người trông bằng `run_epic.sh <n> --batch`, chỉ trên Emulator hoặc mock, không việc "Ask Vuong" (không dịch vụ trả phí mới, không secret, không `prod`), theo `docs/riverpod-guide.md`.

### 4.6 sprint-status.yaml

Sinh bằng `sprint_plan.py generate` của `bmad-sprint-planning`: thêm `epic-21`, `epic-22`, `epic-23` (`backlog`), 17 key story `backlog` (đều ≤ 60 ký tự), ba `epic-2x-retrospective: optional`; 164 mục cũ giữ nguyên trạng thái; `validate` qua.

## 5. Bàn giao

- **Phạm vi:** Moderate–Major — backlog thêm ba epic và đổi thứ tự sau Epic 16; không cần replan P1 ngoài việc lùi Story 9.5, Epic 20.
- **Vuong:** duyệt §6 (không chặn pipeline); duyệt PR tài liệu này; sau Epic 21, so vài con số (★ mục tiêu, trạng thái ngày) với file Excel thật trên máy mình.
- **Dev loop:** `run_epic.sh 21 --batch` → 22 → 23 sau khi Epic 16 gộp; trước khi sửa `firestore.rules`, `lib/data/firestore/`, `functions/` đọc AD-3…AD-6, AD-12, AD-20…AD-22, AD-35, AD-36. Không mở, chép hay đọc file trong `local/`.
- **Pháp lý:** người có chuyên môn xem câu chữ màn đồng ý và đoạn chính sách (Q-NUT-7) trước beta công khai (P2); không chặn P1 cho gia đình.
- **Tiêu chí xong:** UJ-8 chạy đầu cuối trên Emulator (web, và Android theo chính sách `--android-qa`); Rules có test cho mọi điều kiện của AD-35; mọi công thức của FR-73, FR-75, FR-77 có vector test và bản TS khớp Dart; không dữ liệu Ăn uống trong Analytics/log.

## 6. Giả định và câu hỏi cho Vuong

Mọi mục dưới đây là `[ASSUMPTION]`, đã ghi tại chỗ trong tài liệu; sai thì sửa tại chỗ gốc.

1. **Lối vào (UX-Q36):** mục "Ăn uống" trong hub "Hộ và Cài đặt" + thẻ "Hôm nay ăn gì" trên Home; không thêm ô thứ sáu ở thanh dưới.
2. **Tab trong module (UX-Q37):** `primary-tabs` Hôm nay · Đi chợ · Cá nhân.
3. **Thẻ Home (UX-Q38):** ngay sau Period card; bữa kế tiếp đổi lúc 10:00 / 14:00 / 17:00.
4. **Mục tiêu tuần (Q-NUT-1):** ★ × 7 (đã áp mức tối thiểu), khác cột "Tối đa / tuần" của file Excel = (TDEE − thâm hụt/ngày) × 7; chỉ khác khi chạm mức tối thiểu.
5. ~~**Người xem (Q-NUT-2)**~~ — **Đã quyết (Vuong chốt 13/12/2026, ngược với đề xuất, §7).** Còn `[ASSUMPTION]`: Người ghi tạm khoá như Người xem; Người xem không sửa mục tiêu của mình, không đánh dấu "Đã mua"; xoá, khôi phục được món phát sinh của mình.
6. **Đi chợ, cột "🛒 Đi chợ?" (Q-NUT-3, UX-Q39):** Không → Thực phẩm "Mua sẵn – ăn ngoài", hiện ở mục riêng cuối danh sách (như file Excel), không ô Đã mua; Có/trống → "Tự nấu – cần mua". Cột P–T (SL theo người, Loại, Hạng mua, Hạng ngoài) là công thức, không nhập; thứ tự trong nhóm theo `sort_order` rồi tên.
7. **Nhập lại (Q-NUT-4):** dòng thực đơn và lần cân đã có giữ bản trong app; Thực phẩm khác số liệu mặc định "Giữ bản trong app"; hoàn tác không gỡ cập nhật Thực phẩm; Người ghi được nhập; không xuất Excel Ăn uống ở P1.
8. **Công tắc AI riêng (Q-NUT-5):** "Cho AI đọc và đề xuất thực đơn" của Chủ hộ, mặc định tắt, cần cả kết nối AI của Hộ; phạm vi OAuth dùng lại `ledger:read`, `ledger:propose`; đề xuất 1–7 ngày, từ hôm nay tới +30 ngày, tối đa 60 món; `list_meal_plan` ≤ 31 ngày, ≤ 2.000 món.
9. ~~**Rời Hộ, xoá tài khoản (Q-NUT-6)**~~ — **Đã quyết (Vuong chốt 13/12/2026, như đề xuất, §7):** xoá hẳn hồ sơ gắn người đó cùng thực đơn và nhật ký cân; hồ sơ không gắn ai giữ nguyên.
10. **Pháp lý (Q-NUT-7):** câu chữ màn đồng ý, đoạn chính sách bảo mật; người lập hồ sơ xác nhận thay người được lập (không đòi từng người lớn tự đồng ý trong app); cha mẹ xác nhận cho trẻ em. Cần xem pháp lý trước beta công khai.
11. **Giới hạn và khoảng hợp lệ:** tối đa 10 hồ sơ mỗi Hộ, một hồ sơ mỗi Thành viên; tuổi 10–100, chiều cao 100–250 cm, cân 20–300 kg, số tuần 1–104, dung sai 0–50%, protein 0,5–3 g/kg, chất béo 10–50%, mức tối thiểu 800–3.000, lượng > 0 và ≤ 10.000, kcal/100 g 0–900, P/C/F 0–100.
12. **Nhãn BMI** theo ngưỡng của file Excel (18,5 / 23 / 25 / 30). Hồ sơ không giảm cân: ★ = max(TDEE, mức tối thiểu), không đường cân kế hoạch.
13. **Nhật ký cân:** "đúng hoặc đi trước kế hoạch" khi chênh ≤ 0,2 kg (như file Excel); nhánh còn lại "chậm hơn kế hoạch y kg" (file Excel không rõ).
14. **Bảng 7 tuần:** các cột ở FR-77 (khoảng ngày, kcal kế hoạch / thực tế, còn dư / vượt, ngày vượt, thâm hụt đạt / cần, ước giảm, luỹ kế, cân KH cuối tuần, cân TB thực tế, protein TB/ngày, hàng Cả kế hoạch); tuần 1 bắt đầu ngày bắt đầu kế hoạch; xem được 7 tuần trước/sau.
15. **Gửi danh sách:** định dạng chữ ở EXPERIENCE §Ăn uống › S67 (tiêu đề "🛒 Đi chợ: …", nhóm, ☐/☑, mục Mua sẵn, "— Gửi từ OurMoney"); web không có Web Share thì chép vào bộ nhớ tạm.
16. **Hành vi nhỏ:** vòng chạm icon trạng thái (chưa → đã ăn → không ăn → chưa); dòng gộp Cả nhà chạm mở danh sách từng người; S62 lưu khi đóng; chép thực đơn một ngày; dòng đã mua xuống cuối nhóm; thông báo một lần cho Thành viên được gắn hồ sơ do người khác lập; "Bắt đầu chặng mới từ lần cân gần nhất"; không bộ Thực phẩm mặc định.
17. **Kỹ thuật:** không outbox, không Lịch sử sửa cho dữ liệu Ăn uống (Firestore SDK tự gửi lại; mất cache trước khi gửi thì mất thay đổi chưa gửi); tải toàn bộ dữ liệu Ăn uống của Hộ, xem lại khi vượt 20.000 món; NFR ≤ 1 giây với 4 hồ sơ, 35.000 món, 500 Thực phẩm.
18. **Vector test** viết tay từ công thức PRD (pipeline không mở file thật); Vuong tự so với file thật sau Epic 21.
19. **Thứ tự** 16 → 21 → 22 → 23 → 9.5 → 20 (Vuong quyết); ước khoảng 2 ngày pipeline.

**Chưa quyết được trong bản này (cần Vuong):** Q-NUT-7 (câu chữ pháp lý), trước beta công khai; không chặn Epic 21.

## 7. Quyết định của Vuong 13/12/2026 (bổ sung)

1. **Q-NUT-2 — Người xem tự ghi cho mình (ngược với đề xuất tạm "chỉ xem").** Người xem được đánh dấu Đã ăn / Không ăn, đổi lượng các món của mình, thêm món phát sinh cho mình và ghi cân nặng của mình, **chỉ trên hồ sơ gắn với membership của chính họ**. Họ vẫn không sửa thực đơn của người khác, hồ sơ và mục tiêu (kể cả của mình `[ASSUMPTION]`), Thực phẩm, dấu "Đã mua" `[ASSUMPTION]`, và không áp dụng đề xuất AI. Người ghi tạm khoá như Người xem `[ASSUMPTION]`. Xoá, khôi phục món phát sinh của mình `[ASSUMPTION]`.
   - **Đã sửa:** PRD FR-72 (Quyền, đoạn "Tự ghi cho mình"), FR-73, FR-76 (Đã mua), FR-77 (Nhật ký cân), §12, §13; spine AD-35 (Rules: ngoại lệ tự ghi kiểm `nutrition_profiles/{profile_id}.membership_id == members/{uid}.membership_id`, chỉ đổi `status`, `quantity`; tạo chỉ món phát sinh; lần cân của mình), AD-36 (Prevents); EXPERIENCE §Ăn uống (nút +, S62, S63, Cân nặng, Đi chợ, Quyền, S68, Sổ giả định); epics FR-72, UX-DR522, UX-DR527, quyết định Epic 21, Story 21.2 (Rules và test cho mọi ca được / bị từ chối), 21.4, 21.8, 22.2, 22.3, 23.3.
2. **Q-NUT-6 — như đề xuất.** Thành viên được gắn rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản thì hồ sơ của họ cùng thực đơn và nhật ký cân bị xoá hẳn. **Đã sửa:** PRD FR-72, §12, §13; spine AD-35; epics FR-72, Story 23.4 (bỏ `[ASSUMPTION]`, ghi "Vuong chốt 13/12/2026").
3. **Q-NUT-7** (câu chữ pháp lý) giữ `[ASSUMPTION]`.
