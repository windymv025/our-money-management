# Sprint Change Proposal — Đám tiệc (sổ tiệc: chi phí, Khách mời, Tiền mừng)

- **Ngày:** 08/12/2026
- **Người yêu cầu:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch, không tương tác (bmad-correct-course)
- **Trạng thái:** đã áp dụng vào PRD, spine, EXPERIENCE.md, DESIGN.md, epics.md, sprint-status.yaml; Vuong đã quyết hai điểm ngày 08/12/2026 (§7, đã áp dụng); các `[ASSUMPTION]` còn lại ở §6 vẫn chờ Vuong duyệt
- **Phân loại:** Moderate (thêm FR-62…FR-65, UJ-7, AD-30, Epic 15 với 6 story; sửa nhỏ AD-8, AD-15, AD-25; không đổi phạm vi epic nào khác)

### Đánh số lại khi gộp 08/12/2026

Gộp lên stack PR #70–#72 (Story 4.11–4.19, 12.9), vốn đã dùng FR-61, AD-29, S47 và UX-DR421–UX-DR449 cho việc khác.

| Cũ | Mới |
|---|---|
| FR-61…FR-64 | FR-62…FR-65 |
| AD-29 | AD-30 |
| S47…S50 | S48…S51 |
| UX-DR421…UX-DR428 | UX-DR497…UX-DR502, UX-DR456…UX-DR457 |

Số trong tài liệu này đã là số mới. Không đổi: UJ-7, UX-Q29–UX-Q32 (đánh số lại 11/12/2026 từ UX-Q28–UX-Q31, và UX-DR450…UX-DR455 thành UX-DR497…UX-DR502, vì main đã dùng các số đó cho Story 4.20, 4.21), Q-EV-1…4, Q-GOLD-1…4. Cùng lúc: lối vào Đám tiệc theo Story 4.19 (⚙ › Đám tiệc trong hub "Hộ và Cài đặt"; desktop qua mục sidebar "Hộ và Cài đặt"), Tài khoản vàng nằm ở tab Tài khoản, trường lọc Đám tiệc nằm trong sheet / popover Bộ lọc (Story 4.14), Chi phí của Đám tiệc dùng khối ngày của Story 4.13; AGENTS.md đã sửa theo §4.4 của hai proposal.

## 1. Tóm tắt vấn đề

**Nguồn:** yêu cầu mới của Vuong (08/12/2026), nguyên văn:

> Tôi còn cần thêm 1 tính năng mới là ghi lại được thông tin đám tiệc, chi phí và tiền mừng, có thể xem trong các báo cáo và màn hình danh sách chung cũng có màn hình riêng để xem lại thông tin cho từng đám tiệc. Đặc biệt cho phép import nội dung từ file excel vào (có thể cần đề xuất 1 template cho người dùng tải về và import thông tin vào). Nội dung của bữa tiệc có thể là tiệc cưới, tiệc sinh nhật, tiệc thôi nôi, tang lễ... sẽ có ngân sách dự kiến, các khoản chi cho bữa tiệc, một số chỗ để note thông tin như địa điểm nhà hàng/dịch vụ nhận tiệc, thông tin khách mời (họ tên, quan hệ (đồng nghiệp/bạn chung/bạn cô dâu/bạn chú rể... có thể gợi ý một số lựa chọn có sẵn và cho phép người dùng bổ sung thêm), số tiền mừng của họ, số người đi cùng...), sau đó sẽ có thống kê, để xem lại thu chi dạng biểu đồ và tiền lời/lỗ...

Không phải lỗi kỹ thuật; là tính năng mới. **Money Manager không có tính năng này, nên quy tắc Money Manager (PRD §0) không áp dụng**; đây là phần riêng của OurMoney.

**Quyết định đề xuất (chi tiết ở §4):**
- Tên: **Đám tiệc** (en: *Events*); thuật ngữ mới **Khách mời** (*guest*), **Tiền mừng** (*gift money*).
- Chi phí và Thu của Đám tiệc là **Giao dịch thật** có trường `event_id`, nên Số dư, Sổ, Báo cáo, Ngân sách tự đúng.
- **Khách mời không là Giao dịch.** Tiền mừng vào sổ bằng **vài khoản Thu** gắn Đám tiệc (mỗi Tài khoản tiền nhận một khoản); màn Đám tiệc đối chiếu tổng theo danh sách Khách mời với số đã ghi sổ và có "Ghi phần chênh vào sổ".
- Lối vào: **một mục trong hub Hộ** (desktop: một mục sidebar), không thêm tab thứ năm; cộng nhãn Đám tiệc trên dòng Giao dịch và ô Đám tiệc ở form ghi.
- Nhập/xuất Excel dùng lại toàn bộ bộ máy Epic 9 (đọc `.xlsx` trên máy, UUID v5, `import_batch_id`, hoàn tác).
- Không Command mới, không token màu/chữ mới.
- **Sổ đi đám** (Tiền mừng nhà mình mừng người khác) để backlog; bản này chỉ có Tra cứu Khách mời để đáp lễ (Vuong xác nhận 08/12).
- Tổng kết hiện **Thu, Chi và Tổng = Thu − Chi** có dấu (dương màu Thu, âm màu Chi); không nói "lời/lỗ" ở đâu cả (Vuong xác nhận 08/12, §7).

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story kích hoạt | [x] | Không có; yêu cầu mới của chủ sản phẩm |
| 1.2 Vấn đề cốt lõi | [x] | Thiếu cách theo dõi chi phí, Khách mời, Tiền mừng và Thu − Chi theo từng dịp |
| 1.3 Bằng chứng | [x] | Yêu cầu nguyên văn ở §1 |
| 2.1 Epic hiện tại (10, đang chạy trên `auto/epic-10`) | [x] | Không đổi phạm vi Epic 10 |
| 2.2 Thay đổi cấp epic | [x] | Thêm Epic 15 |
| 2.3 Epic tương lai | [!] | Story 4.5 (lọc), 4.6/4.7 (Báo cáo), 5.1/5.2 (xuất), 9.1/9.4 (nhập, hoàn tác) đã xong: Epic 15 mở rộng chúng, không sửa lại AC cũ. Epic 11 (sao chép, sửa hàng loạt) chưa làm: sao chép giữ `event_id`; sửa hàng loạt chưa có trường Đám tiệc `[ASSUMPTION]` |
| 2.4 Epic mới | [x] | Epic 15 "Đám tiệc — chi phí, Khách mời và Tiền mừng", 6 story |
| 2.5 Thứ tự epic | [x] | Sau Epic 14 (theo hướng dẫn của Vuong); chỉ dựa vào Epic 3, 4, 5, 6, 9 đã xong |
| 3.1 PRD | [!] | §0, §2.1, §2.3 (UJ-7), §3, §4.17 mới (FR-62…FR-65), §7, §9.1, §9.4, §12, §13 |
| 3.2 Kiến trúc | [!] | AD-30 mới; AD-8, AD-15, AD-25 sửa nhỏ; `binds`, đường dẫn Firestore, ER, tên tính năng `events`, Capability map |
| 3.3 UX | [!] | EXPERIENCE: IA, S48–S51, §Đám tiệc, UJ-7, bảng riêng tư, S11, bộ lọc, UX-Q29/30; DESIGN: component `event-card`, `event-chip`, `event-summary`, `guest-row` (chỉ phần văn xuôi, không đụng frontmatter) |
| 3.4 Tài liệu khác | [!] | AGENTS.md: thêm thuật ngữ (§5, Vuong sửa tay); chính sách bảo mật (CR-2): một đoạn về dữ liệu Khách mời |
| 4.1 Điều chỉnh trực tiếp | [x] | Khả thi, chọn |
| 4.2 Rollback | [N/A] | Không có gì cần hoàn tác |
| 4.3 Xem lại MVP | [x] | P1 thêm FR-62…FR-65 `[ASSUMPTION: thuộc P1]`; không bỏ gì |

### Epic

- **Epic 15 (mới):** 6 story (§4.5). Dựa vào Epic 3 (`LedgerWriter`, `LedgerStore`, form S11), Epic 4 (lọc, Báo cáo, `chart-frame`), Epic 5 (xuất), Epic 6 (Quỹ riêng), Epic 9 (nhập Excel, hoàn tác). Không dựa vào Epic 10–14.
- **Epic 10–14:** không đổi. Epic 14 (MCP): `list_transactions` trả `event_id` như mọi trường khác; MCP chưa đọc Đám tiệc ở P1.
- **Epic đã xong:** không mở lại; phần mở rộng (chip lọc, bộ lọc Báo cáo, cột xuất, JSON) nằm trong AC của Story 15.3.

### Tài liệu

- **PRD:** §0 đánh số FR tới FR-65; §2.1 một việc cần làm mới; §2.3 UJ-7; §3 ba thuật ngữ; §4.17 Đám tiệc (FR-62…FR-65 + NFR riêng); §7 đoạn dữ liệu Khách mời; §9.1 thêm FR-62…FR-65; §9.4 Sổ đi đám; §12 Q-EV-1…Q-EV-4; §13 giả định.
- **Spine:** AD-30 mới; AD-8 câu về `event_id`; AD-15 thêm tên Đám tiệc, dữ liệu Khách mời vào danh sách không đi ra; AD-25 binds FR-65; frontmatter `binds: FR-1..FR-65`, `updated`; đường dẫn `events`, `event_guests`; ER; tên tính năng `events`; Capability map.
- **EXPERIENCE.md:** hub Hộ và sidebar; S48–S51; mục §Đám tiệc; UJ-7; dòng bảng riêng tư; S11 chip Đám tiệc; chip lọc Đám tiệc; UX-Q29, UX-Q30; Sổ giả định.
- **DESIGN.md:** nhóm component "Đám tiệc (S48–S51)" trong §Components.
- **epics.md:** FR-62…FR-65 vào Requirements Inventory và FR Coverage Map; UX-DR497…UX-DR502, UX-DR456…UX-DR457; Capability map; Epic List; Epic 15 chi tiết.
- **sprint-status.yaml:** `epic-15`, 6 story `backlog`, `epic-15-retrospective: optional`, sinh bằng script của `bmad-sprint-planning` (giữ nguyên mọi trạng thái cũ).

### Kỹ thuật

- Firestore: `households/{hid}/events/{id}`, `households/{hid}/event_guests/{id}` ở sổ chung; `event_id` tuỳ chọn trên Thu/Chi ở cả hai vùng. Thêm trường, không phá schema (AD-12).
- `firestore.rules` + `test/rules/`: Rules cho hai collection mới và cho `event_id`; không tốn lần `get` thêm.
- `lib/domain/events/` (entity, hàm thuần `eventTotals`, gợi ý suy ra), DTO trong `lib/data/firestore/`, listener trong sync, màn trong `lib/presentation/events/`, ARB `vi`/`en`.
- Không Command mới; `deleteHousehold` đã `recursiveDelete` cả cây Hộ (thêm assert vào test sẵn có).
- Excel: dùng `xlsx_encoder.dart`/`xlsx_reader.dart` sẵn có; thêm `dataValidation` và sheet danh sách ẩn vào bộ ghi. Không thêm package.
- Chi phí vận hành: thêm hai listener mỗi Hộ; với quy mô gia đình (vài Đám tiệc, vài trăm Khách mời một năm) không đáng kể.

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp (Direct Adjustment):** thêm FR, AD-30, Epic 15; không rollback, không bỏ phạm vi.

- **Lý do:** tính năng đứng trên các lớp đã có. Gắn Giao dịch bằng `event_id` giữ mọi bất biến của sổ (Số dư, Báo cáo, Quỹ riêng, Lịch sử sửa) mà không thêm loại Giao dịch; Khách mời là dữ liệu riêng nên Sổ không bị ngập hàng trăm dòng Tiền mừng.
- **Công sức:** vừa. Phần tốn nhất: 15.1 (Rules, sync, contract test), 15.5 (biểu đồ, golden) và 15.6 (mẫu Excel có danh sách chọn, nhập hai sheet).
- **Rủi ro:**
  - Riêng tư người ngoài Hộ: tên và Tiền mừng của Khách mời là dữ liệu cá nhân; chặn khỏi Analytics, log, báo lỗi; không thu số điện thoại, địa chỉ; cần xác nhận pháp lý (PRD §7).
  - Lệch giữa danh sách Khách mời và sổ: chấp nhận có chủ đích, hiện rõ số chênh và một nút để ghi.
  - Hiệu năng danh sách 1.000 Khách mời trên web điện thoại: danh sách ảo hoá, tổng là hàm thuần có test hiệu năng.
  - Báo cáo tháng bị một đám cưới làm lệch: bộ lọc "Không tính Đám tiệc".
- **Ảnh hưởng tiến độ:** thêm một epic sau Epic 14; không đổi mốc epic khác.

## 4. Đề xuất sửa chi tiết (đã áp dụng)

Văn bản đầy đủ nằm ở tài liệu đích; dưới đây là các quyết định và các chỗ sửa nhỏ dạng cũ → mới.

### 4.1 PRD — `prds/prd-our-money-management-2026-11-24/prd.md`

- **§4.17 Đám tiệc (mới):** FR-62 Đám tiệc · FR-63 Chi phí và Thu của Đám tiệc · FR-64 Khách mời và Tiền mừng · FR-65 Tổng kết, biểu đồ và file Excel của Đám tiệc · NFR riêng (≤ 1 giây với 1.000 Khách mời và 200 khoản Chi; không tên/Tiền mừng trong Analytics, log).
- **§2.3 UJ-7** "Minh và Lan lo đám cưới em gái Lan" (tạo Đám tiệc → gắn khoản Chi → nhập Khách mời từ Excel → Thêm nhanh tối đám cưới → ghi Tiền mừng vào sổ → Thu, Chi, Tổng và biểu đồ → Báo cáo "Không tính Đám tiệc" → xuất Excel).
- **§3:** thêm **Đám tiệc**, **Khách mời**, **Tiền mừng**.
- **§0:** `FR-1 tới FR-57` → `FR-1 tới FR-65`.
- **§7:** đoạn mới về dữ liệu Khách mời (người ngoài Hộ; chỉ các trường của FR-64; không vào Analytics, log; có trong file xuất; xoá cùng Đám tiệc hoặc Hộ; chính sách bảo mật thêm một đoạn) `[ASSUMPTION: không cần đồng ý của từng Khách mời — cần xác nhận pháp lý]`.
- **§9.1:** `… FR-58…FR-60 (…)` → `… FR-58…FR-60 (…), FR-62…FR-65 (Đám tiệc, Epic 15 sau Epic 14; …) [ASSUMPTION: thuộc P1]`.
- **§9.4:** thêm "Sổ đi đám" (Q-EV-1).
- **§12:** Q-EV-1…Q-EV-4. **§13:** nhóm giả định "Đám tiệc".

### 4.2 Kiến trúc — `ARCHITECTURE-SPINE.md`

- **AD-30 (mới) — Đám tiệc, Khách mời và liên kết Giao dịch:**
  - `events` và `event_guests` là collection sổ ở **sổ chung**, ghi qua `LedgerWriter`, đủ trường AD-12, xoá mềm, offline, đồng bộ AD-21. Trường loại là `event_type` (không dùng `kind`, vốn bất biến và dành cho Giao dịch).
  - `event_guests` là collection phẳng theo Hộ (như `installment_plans`), có `event_id`.
  - `event_id` tuỳ chọn trên Thu/Chi ở cả hai vùng; Chuyển khoản và phí không có; Mẫu, định kỳ, đề xuất AI chưa mang ở P1.
  - Khách mời và Giao dịch **không** là bản ghi đi kèm của Đám tiệc: xoá Đám tiệc là một document, Khách mời ẩn khi đọc, Giao dịch giữ `event_id` và hiện "(đã xoá)" — cùng tinh thần AD-27.
  - Gợi ý loại và quan hệ là phép suy ra (như Tag).
  - Mọi tổng là hàm thuần `domain/events/` qua `ledgerVisibility` / `balanceContribution` và `domain/money/`; không lưu tổng.
  - Rules: kiểm Vai trò, kiểu, độ dài, enum; `event_id` không tra tồn tại (không tốn `get`); chỉ trên `income`/`expense`, không trên `fee_of`.
  - Nhập/xuất theo AD-25, AD-15; UUID v5 `(hid, "event:" + event_id + ":guests|costs", dấu vân tay dòng)`.
  - Không Command mới; `deleteHousehold` phủ sẵn.
- **AD-8:** thêm `- \`event_id\` (Đám tiệc, AD-30) là liên kết tuỳ chọn trên Thu/Chi, không phải \`kind\` hay \`origin\`; Đám tiệc và Khách mời không là bản ghi đi kèm.`
- **AD-15:** `… tên Tài khoản tiền, Danh mục hay Quỹ.` → `… tên Tài khoản tiền, Danh mục hay Quỹ, tên Đám tiệc hay dữ liệu Khách mời (AD-30).`
- **AD-25:** `Binds: FR-30, FR-52, FR-57` → `Binds: FR-30, FR-52, FR-57, FR-65`.
- Frontmatter `binds: [FR-1..FR-65, …]`, `updated: '2026-12-08'`; Consistency Conventions thêm tên tính năng `events`; đường dẫn Firestore, ER, Capability map.

Lý do: giữ AD-2/AD-11 (không tổng lưu cứng), AD-3/AD-4 (Quỹ riêng), AD-8 (không `kind` mới), AD-12 (chỉ thêm trường), AD-20 (một cổng ghi).

### 4.3 UX — `EXPERIENCE.md`, `DESIGN.md`

- **Lối vào:** hub Hộ `… Tài khoản tiền · Quỹ · Danh mục …` → `… Tài khoản tiền · Quỹ · Đám tiệc · Danh mục …` (mục nằm trong hub Hộ, mở hub từ đâu cũng vậy: sau Story 4.19 là nút ⚙ trên thanh trên); sidebar `… Funds · Categories …` → `… Funds · Events · Categories …` `[ASSUMPTION — UX-Q29]`. **[Gộp 08/12/2026]** Trên nền Story 4.19: hub "Hộ và Cài đặt" `Thành viên & Lời mời · Cài đặt Hộ · Đám tiệc · Danh mục …`; desktop không có mục sidebar riêng, vào qua mục "Hộ và Cài đặt". Không thẻ trên Home `[ASSUMPTION — UX-Q30]`.
- **Bề mặt mới:** S48 Danh sách Đám tiệc (+ Tra cứu Khách mời), S49 Chi tiết Đám tiệc (Tổng quan · Chi phí · Khách mời), S50 Form Đám tiệc, S51 Form Khách mời + Thêm nhanh.
- **S11:** `Tag, Ảnh` → `Tag, Ảnh, Đám tiệc` (chip chỉ ở Thu, Chi).
- **Lọc:** chip lọc Sổ/S14 `… Tag, Loại …` → `… Tag, Đám tiệc, Loại …`; S16 bộ lọc Tất cả / một Đám tiệc / Không tính Đám tiệc.
- **Riêng tư:** dòng mới trong bảng "Quyền riêng tư Quỹ riêng trên mọi bề mặt".
- **DESIGN §Components:** nhóm "Đám tiệc (S48–S51)": `event-card`, `event-chip`, `event-summary`, `guest-row`, cách dùng `chart-frame`/`budget-bar` cho biểu đồ Đám tiệc. Chỉ token có sẵn; frontmatter không đổi (test đọc frontmatter).

### 4.4 AGENTS.md — đề xuất, Vuong sửa tay (không sửa trong thay đổi này) — đã áp khi gộp 08/12/2026

```
Section: Conventions that differ from defaults — dòng "Terms:"

OLD: … Định kỳ = recurring, Trả góp = installment.
NEW: … Định kỳ = recurring, Trả góp = installment, Đám tiệc = event, Khách mời = guest, Tiền mừng = gift money.
```

Và thêm `lib/domain/events/` vào danh sách "Before editing … read spine AD-3 to AD-6, AD-12 and AD-20 to AD-22" kèm AD-30 `[ASSUMPTION]`.

### 4.5 Epic 15 — `epics.md`

| Story | Tiêu đề | Nội dung chính | Test |
|---|---|---|---|
| 15.1 | Dữ liệu Đám tiệc, Khách mời và liên kết Giao dịch | entity, DTO, `LedgerWriter`, listener, Rules, `eventTotals`, gợi ý suy ra | unit, contract (memory + Emulator), Rules, assert `deleteHousehold` |
| 15.2 | Tạo, sửa và xem danh sách Đám tiệc | S48, S50, khung S49, lối vào hub/sidebar, xoá/khôi phục, Đã xong | widget, golden, `integration_test` |
| 15.3 | Gắn khoản Thu, Chi vào Đám tiệc | chip S11, `event-chip`, tab Chi phí, khoản dự kiến "Ghi vào sổ", lọc Sổ/S14/S16, cột xuất, JSON | unit, widget, `integration_test` |
| 15.4 | Khách mời và Tiền mừng | S49 tab Khách mời, S51, Thêm nhanh, tìm/lọc/sắp xếp, Tra cứu Khách mời | unit, widget, `integration_test`, test lọc `ErrorReporter` |
| 15.5 | Tổng kết, đối chiếu Tiền mừng và biểu đồ của một Đám tiệc | `event-summary` (Thu, Chi, Tổng = Thu − Chi), "Ghi phần chênh vào sổ", ba biểu đồ, Tổng trên S48, NFR ≤ 1 giây | unit (hiệu năng), golden sáng/tối/200%, `integration_test` |
| 15.6 | Nhập và xuất Excel cho Đám tiệc | file mẫu có danh sách chọn, nhập hai sheet, chống trùng, hoàn tác, xuất, round-trip | unit (fixture `test/fixtures/events/`), `integration_test` UJ-7 |

Mỗi story có AC Given/When/Then đầy đủ trong `epics.md`. Không story nào cần Functions test mới ngoài assert ở 15.1; Rules test chỉ ở 15.1 (story sau đổi Rules thì thêm test tương ứng).

### 4.6 sprint-status.yaml

Sinh bằng `sprint_plan.py generate` của `bmad-sprint-planning`: thêm `epic-15: backlog`, 6 key story `backlog`, `epic-15-retrospective: optional`; 130 mục cũ giữ nguyên trạng thái.

## 5. Bàn giao

- **Phạm vi:** Moderate — backlog thêm một epic; không cần replan.
- **Vuong:** duyệt §6; AGENTS.md đã sửa theo §4.4 khi gộp 08/12/2026; quyết thứ tự (mặc định sau Epic 14).
- **Dev loop (`run_epic.sh 15`, có thể `--batch`):** làm 15.1 → 15.6 theo thứ tự; trước khi sửa `firestore.rules`, `lib/data/firestore/` đọc AD-3…AD-6, AD-12, AD-20…AD-22, AD-30.
- **Tiêu chí xong:** UJ-7 chạy đầu cuối trên Emulator (web, và Android theo chính sách); Rules có test cho mọi điều kiện của AD-30; tổng của Đám tiệc khớp tay trên dữ liệu mẫu; không tên Khách mời hay Tiền mừng nào trong log/Analytics.

## 6. Giả định và câu hỏi cho Vuong

1. ~~**Q-EV-1 Sổ đi đám**~~ — **Đã quyết (Vuong xác nhận 08/12, §7):** để backlog, không là story của Epic 15; bản này chỉ có Tra cứu Khách mời.
2. ~~**Q-EV-2 Lời/Lỗ**~~ — **Đã quyết (Vuong xác nhận 08/12, §7):** không có khái niệm lời/lỗ; tổng kết hiện Thu, Chi và Tổng = Thu − Chi theo Giao dịch **đã ghi sổ** (khớp Số dư, Báo cáo), dương màu Thu, âm màu Chi, 0 trung tính; tổng theo danh sách Khách mời và số chênh vẫn hiện riêng để đối chiếu.
3. **Tiền mừng vào sổ** bằng vài khoản Thu (mỗi Tài khoản tiền một khoản), không mỗi Khách mời một Giao dịch `[ASSUMPTION]`. Khớp với quyết định ở §7 (Sổ gọn, chi tiết ở màn Đám tiệc) nhưng Vuong chưa trả lời riêng câu này.
4. **Danh mục Thu "Tiền mừng"** không thêm vào bộ mặc định (bộ đó theo Money Manager); Chủ hộ tạo từ picker khi cần `[ASSUMPTION]`.
5. **Q-EV-3:** Đám tiệc và danh sách Khách mời cả Hộ thấy (kể cả Người xem); chưa có Đám tiệc riêng tư `[ASSUMPTION]`.
6. **Q-EV-4:** Tiền mừng bằng vàng/hiện vật chỉ ghi chú, không tính vào Thu hay Tổng `[ASSUMPTION]`.
7. **UX-Q29/30:** mục Đám tiệc nằm trong hub Hộ, mở hub từ đâu cũng vậy (sau Story 4.19 là nút ⚙; desktop qua mục sidebar "Hộ và Cài đặt"), không thẻ trên Home `[ASSUMPTION]`.
8. Thuộc **P1**, chạy sau Epic 14 `[ASSUMPTION]`.
9. Báo cáo có bộ lọc **"Không tính Đám tiệc"**; chuyển khoản không gắn Đám tiệc.
10. Loại gợi ý: Cưới, Đám hỏi, Sinh nhật, Đầy tháng/Thôi nôi, Tân gia, Tang lễ, Khác; quan hệ gợi ý: Họ hàng, Bạn chung, Bạn cô dâu, Bạn chú rể, Đồng nghiệp, Hàng xóm, Đối tác, Khác (+ tự thêm).
11. **Pháp lý:** hộ gia đình tự ghi danh sách khách cho việc riêng không cần đồng ý từng khách; không thu số điện thoại, địa chỉ — cần người có chuyên môn xác nhận cùng CR-6…CR-9 `[ASSUMPTION]`.

## 7. Quyết định của Vuong 08/12/2026

**Nguyên văn:**

> 1. Sổ đi đám duyệt
> 2. Mục tiêu của tôi không phải nói thẳng ra là lời lỗ bao nhiêu mà hiện ra con số tổng từ thu bao nhiêu - chi bao nhiêu, số dương thì màu giống màu thu, số âm thì màu giống màu chi. Còn toàn bộ giao dịch là tiền vào tài khoản hay quỹ nào đều được tính vào quỹ tương ứng và xuất hiện trong các màn hình báo cáo và sổ giao dịch với nội dung không cần quá chi tiết, tương tự như các giao dịch thông thường chỉ có đánh tag hoặc chỉ rõ là nó đến từ đám tiệc nào hoặc chi cho đám tiệc nào và chi cho việc gì, muốn xem chi tiết thì xem ở màn hình đám tiệc.

**Cách hiểu và chỗ đã sửa:**

1. **Sổ đi đám** (Q-EV-1): duyệt đề xuất — Sổ đi đám ở backlog, không là story của Epic 15; Epic 15 giữ Tra cứu Khách mời để đáp lễ. Sửa: PRD §9.4, §12, §13.
2. **Không "lời/lỗ"** (Q-EV-2): bỏ mọi chữ "lời/lỗ", "lãi/lỗ" khỏi chuỗi giao diện, component và AC. Tổng kết của một Đám tiệc hiện **Thu** (tổng Thu gắn Đám tiệc), **Chi** (tổng Chi gắn Đám tiệc) và **Tổng = Thu − Chi** có dấu: dương màu Thu (`income-text`), âm màu Chi (`expense-text`), 0 trung tính — đúng cặp màu người dùng chọn (Story 13.1). Biểu đồ, nhãn, câu đọc của trình đọc màn hình cũng chỉ dùng Thu, Chi, Tổng. Đối chiếu tổng theo danh sách Khách mời với số đã ghi sổ và nút "Ghi phần chênh vào sổ" giữ nguyên (không mâu thuẫn). Sửa: PRD UJ-7, §4.17, FR-62, FR-65, §12, §13; spine AD-30 (danh sách con số của `domain/events/`); EXPERIENCE UJ-7, §Đám tiệc; DESIGN `event-card`, `event-summary`, biểu đồ; epics.md FR-65, UX-DR456, Epic 15, Story 15.1, 15.5 (thêm AC quét ARB không có "lời/lỗ/lãi/profit/loss"; golden Tổng dương/âm/0).
3. **Đám tiệc trong sổ**: xác nhận thiết kế sẵn có và ghi rõ — mọi khoản Thu, Chi của Đám tiệc là Giao dịch thường trên Tài khoản tiền hay Quỹ thật sự nhận/trả tiền, tính vào Số dư của nó, hiện trong Sổ và mọi Báo cáo như mọi Giao dịch. Trong Sổ, S12, S14 và Báo cáo dòng gọn như dòng thường (Danh mục, ghi chú nói chi cho việc gì) cộng **một** `event-chip` (icon, không emoji) tên Đám tiệc; mọi chi tiết (Khách mời, Ngân sách, phân bổ, biểu đồ) chỉ ở S49. Sửa: PRD §4.17, FR-63; EXPERIENCE §Đám tiệc; DESIGN `event-chip`; epics.md FR-63, UX-DR502, Epic 15, Story 15.3 (AC dòng gọn và AC tổng Sổ/Báo cáo).

**Chưa trả lời, vẫn là `[ASSUMPTION]`** (§6): ~~Tiền mừng vàng/hiện vật chỉ ghi chú; cả Hộ kể cả Người xem thấy Đám tiệc; Epic 15 chạy sau Epic 14~~ (đã trả lời, §8); không thêm Danh mục "Tiền mừng" mặc định; lối vào trong hub Hộ (mở hub từ đâu cũng vậy — sau Story 4.19 là nút ⚙ trên thanh trên, tab thứ năm thành "Tài khoản"; desktop qua mục sidebar "Hộ và Cài đặt"); xác nhận pháp lý.

Không đổi tiêu đề story nào, nên không đổi key trong `sprint-status.yaml`.

## 8. Quyết định thêm của Vuong 08/12/2026 (sau §7)

1. **Tiền mừng vàng, hiện vật (Q-EV-4):** cho phép chỉ ghi chú, hoặc với vàng ghi vào một Tài khoản vàng gắn Đám tiệc; thêm Tài khoản vàng, giá quy đổi và cập nhật giá tự động. Epic 15 giữ phần chỉ ghi chú (trường `gift_in_kind`, ô "Quà hiện vật" ở S51, cột Excel, không vào tổng nào: Story 15.1, 15.4, 15.6); phần vàng là Epic 16 mới, Story 16.5. Chi tiết: `sprint-change-proposal-2026-12-08-gold-prices.md`.
2. **Ai thấy Đám tiệc (Q-EV-3):** cả Hộ, kể cả Người xem. Bỏ `[ASSUMPTION]` ở PRD §12 và Epic 15.
3. **Thứ tự:** Epic 15 chạy sau Epic 14 (Vuong xác nhận); Epic 16 sau Epic 15.

Cùng lần sửa này: AC `integration_test` của Story 15.6 còn sót "Lời/Lỗ" đã đổi thành "Thu, Chi, Tổng" cho khớp §7.
