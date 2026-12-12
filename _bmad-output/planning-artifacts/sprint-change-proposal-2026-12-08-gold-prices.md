# Sprint Change Proposal — Vàng và giá thị trường (Tài khoản vàng, giá quy đổi, giá vàng và tỷ giá tự động)

- **Ngày:** 08/12/2026
- **Người yêu cầu:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch, không tương tác (bmad-correct-course)
- **Trạng thái:** đã áp dụng vào PRD, spine, EXPERIENCE.md, DESIGN.md, epics.md, sprint-status.yaml trên nhánh `docs/party-book`, gộp lên stack kế hoạch trên nhánh `docs/party-gold`; Q-GOLD-1…4 và giả định 5–8 ở §7 đã quyết (Vuong xác nhận 08/12; Q-GOLD-4 đổi: có Quỹ riêng bằng vàng, và Thành viên tự tạo được Loại vàng riêng cho Quỹ của mình, xem §8), giả định 9–13 còn chờ; AGENTS.md đã sửa theo §4.4 khi gộp 08/12/2026
- **Phân loại:** Moderate (thêm FR-66…FR-68, AD-31, Epic 16 với 5 story; sửa FR-7, FR-10, FR-11, FR-64, §8 của PRD; sửa AD-5, AD-6, AD-10, AD-11, AD-15, AD-30; sửa nhỏ Epic 15)

### Đánh số lại khi gộp 08/12/2026

Gộp lên stack PR #70–#72 (Story 4.11–4.19, 12.9) cùng Epic 15 (đã đánh số lại, xem proposal Đám tiệc).

| Cũ | Mới |
|---|---|
| FR-65…FR-67 | FR-66…FR-68 |
| AD-30 | AD-31 |
| S51…S53 | S52…S54 |
| UX-DR429…UX-DR436 | UX-DR458…UX-DR465 |
| (Epic 15) FR-61…FR-64, AD-29 | FR-62…FR-65, AD-30 |

Số trong tài liệu này đã là số mới. Không đổi: UJ-7, UX-Q29–UX-Q32 (đánh số lại 11/12/2026 từ UX-Q28–UX-Q31 vì main đã dùng UX-Q28), Q-EV-1…4, Q-GOLD-1…4. Cùng lúc: lối vào Đám tiệc theo Story 4.19 (⚙ › Đám tiệc trong hub "Hộ và Cài đặt"; desktop qua mục sidebar "Hộ và Cài đặt"), Tài khoản vàng nằm ở tab Tài khoản, trường lọc Đám tiệc nằm trong sheet / popover Bộ lọc (Story 4.14), Chi phí của Đám tiệc dùng khối ngày của Story 4.13; AGENTS.md đã sửa theo §4.4 của hai proposal.

## 1. Tóm tắt vấn đề

**Nguồn:** quyết định của Vuong ngày 08/12/2026 cho câu hỏi Q-EV-4 của Epic 15 (Tiền mừng bằng vàng, hiện vật), nguyên văn:

> Cho phép chỉ ghi chú hoặc tính chung vào tài khoản loại vàng, cho phép người dùng lập tài khoản vàng và config giá trị quy đổi cho khoản vàng đó ra tiền, nó sẽ tính là khoản riêng và cho phép người dùng xem giá trị quy đổi của số vàng đó sang tiền. Cân nhắc cho đọc API từ nguồn khác để cập nhật lại giá vàng trong App cũng như giá quy đổi giữa các loại tiền tệ.

Cùng ngày Vuong chốt hai điểm còn mở của Epic 15: (2) cả Hộ, kể cả Người xem, thấy Đám tiệc (Q-EV-3); (3) Epic 15 chạy sau Epic 14.

Không phải lỗi; là phạm vi mới. Money Manager không có Tài khoản vàng hay giá tự động, nên quy tắc Money Manager (PRD §0) không áp cho phần vàng; phần tỷ giá vẫn theo FR-11.

**Cách hiểu:**
- Quà của Khách mời có hai cách: **chỉ ghi chú** (quà hiện vật, kể cả vàng, không vào tổng) hoặc, với vàng, **ghi vào Tài khoản vàng** (tính vào Số dư vàng và vào Thu, Tổng của Đám tiệc).
- **Tài khoản vàng** là Tài khoản tiền loại Vàng giữ một số lượng vàng; **"tính là khoản riêng"** hiểu là một tài sản riêng, một dòng riêng trên màn Tài khoản tiền (không phải Quỹ riêng). Riêng việc giữ vàng trong Quỹ riêng thì có, từ quyết định Q-GOLD-4 (§8). Người dùng đặt **giá quy đổi** cho mỗi đơn vị và luôn thấy giá trị quy đổi.
- **"Đọc API từ nguồn khác"**: lấy giá vàng và tỷ giá tự động để cập nhật giá trong app, trong khuôn AD-10 (tỷ giá hiện hành chỉ đổi bằng thao tác của Chủ hộ; giá tự động là gợi ý).

**Quyết định đề xuất (chi tiết ở §4):**
- **Vàng là một tiền tệ hàng hoá.** Mỗi **Loại vàng** (ví dụ "SJC miếng", "Nhẫn 9999") là một tiền tệ của Hộ, mã `XAU-<CHI|LUONG|GRAM>-<UUID v7>`, số lượng là `Money` số nguyên theo đơn vị nhỏ của đơn vị đó. Không thêm trường số lượng riêng.
- **Định giá vàng theo giá hiện hành** (giá trị = số lượng × giá quy đổi hiện hành); báo cáo Thu/Chi vẫn theo giá đã lưu trên từng Giao dịch.
- **Giá thị trường**: scheduled Cloud Function `refreshMarketPrices` ghi một ảnh chụp chung `market_prices/latest`; app chỉ đọc; Chủ hộ "Áp dụng" (một hay nhiều giá) hoặc bật "Tự áp dụng giá thị trường" (mặc định tắt), khi đó tỷ giá hiệu lực là hàm thuần, không ghi gì.
- **Epic 16 chạy sau Epic 15.** Epic 15 giữ quà hiện vật chỉ ghi chú (có trường riêng `gift_in_kind`); Story 16.5 thêm vàng mừng vào Tài khoản vàng.

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story kích hoạt | [x] | Q-EV-4 của Epic 15 (chưa làm) |
| 1.2 Vấn đề cốt lõi | [x] | Không ghi được vàng (tài sản phổ biến của gia đình VN, quà cưới) và giá trị của nó; tỷ giá chỉ nhập tay |
| 1.3 Bằng chứng | [x] | Nguyên văn ở §1 |
| 2.1 Epic hiện tại (10, `auto/epic-10`) | [x] | Không đổi |
| 2.2 Thay đổi cấp epic | [x] | Thêm Epic 16; sửa nhỏ Epic 15 |
| 2.3 Epic tương lai | [!] | Epic 15 (chưa làm): 15.1, 15.4, 15.6 thêm "Quà hiện vật" chỉ ghi chú; sửa một chỗ sót "Lời/Lỗ" ở AC `integration_test` của 15.6. Epic 14 (MCP, chưa làm): Story 16.1 thêm `currency_label`, `unit` vào `list_accounts` và chặn `propose_*` với mã vàng. Story 7.8 (Tiền tệ phụ, đã xong): Epic 16 mở rộng `currencies` và Rules của nó, không mở lại AC cũ |
| 2.4 Epic mới | [x] | Epic 16, 5 story |
| 2.5 Thứ tự epic | [x] | Sau Epic 15 (lý do ở §3) |
| 3.1 PRD | [!] | §0, §2.1, §3, FR-7, FR-10, FR-11, FR-64, FR-65, §4.18 mới (FR-66…FR-68 + NFR), §7, §8, §9.1, §12, §13 |
| 3.2 Kiến trúc | [!] | AD-31 mới; AD-5, AD-6, AD-10, AD-11, AD-15, AD-30 sửa; `binds`, Stack, đường dẫn Firestore, ER, cây mã nguồn, Capability map, Deferred |
| 3.3 UX | [!] | EXPERIENCE: S23, S25, S52–S54, HV-4, S51, §Vàng và giá thị trường mới, bảng riêng tư, UX-Q31/32, Sổ giả định; DESIGN: nhóm component "Vàng và giá thị trường" (văn xuôi, frontmatter không đổi) |
| 3.4 Tài liệu khác | [!] | AGENTS.md: quy tắc tiền và thuật ngữ (§4.4, Vuong sửa tay); chính sách bảo mật: một câu về nguồn giá |
| 4.1 Điều chỉnh trực tiếp | [x] | Khả thi, chọn |
| 4.2 Rollback | [N/A] | Không có gì cần hoàn tác |
| 4.3 Xem lại MVP | [x] | P1 thêm FR-66…FR-68 `[ASSUMPTION: thuộc P1]`; không bỏ gì |

### Epic

- **Epic 16 (mới):** 5 story (§4.5). 16.1–16.4 chỉ dựa vào Epic 3 (`LedgerWriter`), Epic 7 (Story 7.8 Tiền tệ phụ, Chuyển khoản khác tiền tệ), Epic 4 (báo cáo), Epic 5/9 (xuất, nhập), Epic 14 (MCP, sửa nhỏ). 16.5 dựa vào Epic 15.
- **Epic 15:** thêm trường `gift_in_kind` (quà hiện vật, chỉ ghi chú) vào 15.1, 15.4, 15.6; ghi rõ ba quyết định mới của Vuong; sửa chỗ sót "Lời/Lỗ" ở 15.6. Không đổi tiêu đề story, nên không đổi key.
- **Epic 1–14:** không mở lại.

### Tài liệu

- **PRD:** §0 FR tới FR-68; §2.1 một việc cần làm; §3 bốn thuật ngữ (Loại vàng, Tài khoản vàng, Giá quy đổi, Giá thị trường) + "vàng" trong Tài khoản tiền; FR-7 thêm loại vàng; FR-10 định giá vàng; FR-11 bỏ `[ASSUMPTION: nguồn tỷ giá do kiến trúc chọn]`, thêm gạch đầu dòng Vàng và số chữ số; FR-64 quà hiện vật / vàng; FR-65 cột Excel; §4.18 mới; §7 nguồn giá và điều khoản; §8 ngoại lệ có chủ đích cho vàng; §9.1 FR-66…FR-68 và "Vuong xác nhận" thứ tự Epic 15; §12 đóng Q-EV-3, Q-EV-4, mở Q-GOLD-1…4; §13 nhóm "Vàng và giá thị trường".
- **Spine:** như checklist 3.2.
- **EXPERIENCE.md, DESIGN.md:** như checklist 3.3.
- **epics.md:** FR-66…FR-68 (inventory, coverage map), FR-7/FR-11/FR-64 inventory, quy tắc tiền trong yêu cầu kỹ thuật, Capability map, Deferred, UX-DR458…UX-DR465, Epic List, Epic 15 (quyết định + AC), Epic 16 chi tiết.
- **sprint-status.yaml:** `epic-16: backlog`, 5 story `backlog`, `epic-16-retrospective: optional`, sinh bằng `sprint_plan.py generate` của `bmad-sprint-planning` (138 mục cũ giữ nguyên trạng thái).

### Kỹ thuật

- **Dart:** `domain/money/` thêm đọc mã vàng, `minorDigitsOf` cho đơn vị vàng, đổi đơn vị, `marketRateToMain`, `effectiveRate`; định giá Tài khoản vàng trong hàm tài sản ròng; entity `GoldType`, `MarketSnapshot`; `data/firestore/` thêm `MarketPricesRepository` (một listener) và mở rộng repository tiền tệ của Story 7.8; màn S52–S54, `quantity-input`, sheet Cập nhật giá; ARB `vi`/`en`.
- **Firestore:** `currencies/{code}` nhận Loại vàng (thêm trường); `accounts.type` thêm `gold`; `settings/currency.auto_apply_market_prices`; `event_guests.gift_in_kind` (Epic 15), `gift_gold_amount`, `gift_gold_currency` (Epic 16); document gốc `market_prices/latest`. Chỉ thêm trường (AD-12).
- **Rules + `test/rules/`:** `isCurrency` nhận mã vàng; Rules Loại vàng; `market_prices` chỉ đọc; trường mới của `settings/currency`, `event_guests`; Quỹ riêng nhận mã vàng chỉ với `type: fund`, `type: gold` ở vùng riêng bị từ chối (Q-GOLD-4, §8).
- **Functions:** `src/market-prices/` (scheduled `refreshMarketPrices`, adapter mỗi nguồn), có thể thêm `fast-xml-parser`; test với file mẫu và `fetch` giả trên Emulator; Secret Manager cho khoá nguồn (nếu có); cảnh báo Cloud Monitoring. MCP: `list_accounts` thêm hai trường.
- **Chi phí:** 16 lần chạy mỗi ngày, vài request HTTP và một lần ghi Firestore mỗi lần; mỗi client thêm một listener một document. Không đáng kể.

### Vì sao chọn "vàng là tiền tệ" thay vì trường số lượng riêng

| | A. Tiền tệ hàng hoá (chọn) | B. Trường `quantity` riêng trên Tài khoản/Giao dịch |
|---|---|---|
| Quy tắc tiền AGENTS.md | Giữ nguyên: số nguyên đơn vị nhỏ + mã; chỉ mở rộng "mã" | Thêm một loại số thứ hai, mỗi chỗ phải biết |
| Mua/bán vàng | Chuyển khoản khác tiền tệ đã có (`to_amount`, `to_fx_to_main`) | Loại Giao dịch hay trường mới, vi phạm tinh thần AD-8 |
| Báo cáo, Ngân sách, Đám tiệc | Quy đổi qua `fx_to_main` đã có | Mọi hàm tổng phải thêm nhánh |
| Nhập/xuất, MCP, Rules | Sửa nhỏ ở chỗ kiểm mã | Thêm cột, trường, kiểm ở mọi nơi |
| Giá trị theo giá hiện hành | Một hàm định giá cho `type: gold` | Như A |
| Rủi ro | Mã không phải ISO lọt vào chỗ giả định 3 chữ cái (Rules `^[A-Z]{3}$`, định dạng ký hiệu tiền) — test Rules và test định dạng phủ | Sai lệch giữa hai đường tính |

**Đơn vị nằm trong mã** (`CHI`, `LUONG`, `GRAM`) để `minorDigitsOf` vẫn là hàm thuần của mã; **UUID trong mã** để một Hộ có nhiều Loại vàng cùng đơn vị (SJC miếng và Nhẫn 9999 đều theo chỉ nhưng khác giá). Đơn vị nhỏ: chỉ 1/100 (1 ly), lượng 1/1000, gram 1/100.

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp:** thêm FR-66…FR-68, AD-31, Epic 16; Epic 15 thêm một trường ghi chú. Không rollback, không bỏ phạm vi.

- **Thứ tự: Epic 16 sau Epic 15** (Vuong chỉ chốt 15 sau 14). Lý do:
  - Epic 15 đã đủ quyết định và AC; xen Epic 16 vào trước sẽ trì hoãn một tính năng Vuong yêu cầu trước, và đổi phạm vi Epic 15 lần thứ ba.
  - Phần vàng của Đám tiệc chỉ là một story (16.5); Epic 15 tự đứng được với quà hiện vật chỉ ghi chú (đúng lựa chọn thứ nhất của Vuong).
  - Epic 16 rủi ro hơn (nguồn giá bên ngoài, điều khoản, Function mới, đổi quy tắc tiền); để sau cho có thời gian trả lời Q-GOLD-1 trước Story 16.3.
  - Nếu Vuong muốn vàng sớm hơn: 16.1–16.4 không phụ thuộc Epic 15, chạy trước được; khi đó chỉ 16.5 chờ Epic 15.
- **Công sức:** vừa–lớn. Tốn nhất: 16.1 (mã không phải ISO đi qua mọi chỗ kiểm mã: Rules, định dạng, nhập/xuất, MCP), 16.3 (adapter nguồn, kiểm hợp lý, test có file mẫu), 16.4 (hiệu lực theo thời điểm, nhiều bề mặt).
- **Rủi ro:**
  - **Nguồn giá:** phần lớn nguồn vàng VN không có API công khai hay điều khoản cho phép dùng lại; định dạng trang đổi bất kỳ lúc nào. Giảm: adapter riêng + kiểm hợp lý + giữ giá cũ + cảnh báo; luôn còn nhập tay; chỉ bật trên `prod` sau khi kiểm điều khoản (Q-GOLD-1).
  - **Giá sai lan ra cả Hộ:** chỉ là gợi ý mặc định; tự áp dụng là lựa chọn của Chủ hộ; giá bất thường chờ lần chạy sau; Giao dịch cũ không đổi.
  - **Mã không phải ISO:** chỗ nào giả định 3 chữ cái sẽ vỡ; Story 16.1 có test Rules, định dạng, nhập/xuất, MCP.
  - **Định giá khác FR-11:** có chủ đích (vàng theo giá hiện hành, ngoại tệ theo tỷ giá đã lưu); ghi rõ ở FR-67 và AD-31.
- **Ảnh hưởng tiến độ:** thêm một epic sau Epic 15; không đổi mốc epic khác.

## 4. Đề xuất sửa chi tiết (đã áp dụng)

Văn bản đầy đủ ở tài liệu đích; dưới đây là các chỗ sửa dạng cũ → mới.

### 4.1 PRD — `prds/prd-our-money-management-2026-11-24/prd.md`

- **§4.18 Vàng và giá thị trường (mới):** FR-66 Tài khoản vàng · FR-67 Giá quy đổi và giá trị của vàng · FR-68 Cập nhật giá vàng và tỷ giá tự động · NFR riêng.
- **FR-11:**
  ```
  OLD: - Chủ hộ cập nhật được tất cả tỷ giá hiện hành cùng lúc, lấy tự động từ một nguồn công khai hoặc nhập tay; cập nhật áp cho Giao dịch mới, không đổi Giao dịch cũ. `[ASSUMPTION: nguồn tỷ giá do kiến trúc chọn]`
  NEW: - Chủ hộ cập nhật được tất cả tỷ giá hiện hành cùng lúc, nhập tay hoặc áp dụng giá thị trường lấy tự động (FR-68; nguồn và cách áp dụng ở spine AD-31); cập nhật áp cho Giao dịch mới, không đổi Giao dịch cũ.
  ```
  thêm gạch đầu dòng **Vàng** (mọi quy tắc FR-11 áp cho vàng, trừ định giá Số dư) và số chữ số vàng (chỉ 2, lượng 3, gram 2).
- **FR-64:**
  ```
  OLD: …, hình thức nhận (Tiền mặt / Chuyển khoản, tuỳ chọn), ghi chú (ví dụ quà hiện vật, vàng).
  NEW: …, hình thức nhận (Tiền mặt / Chuyển khoản, tuỳ chọn), quà hiện vật (tuỳ chọn, xem dưới), ghi chú.
       - Mừng bằng hiện vật hoặc vàng (Vuong, 08/12/2026): Quà hiện vật — chỉ ghi chú, không vào Thu, Tổng hay tổng Tiền mừng (Epic 15);
         Vàng — số lượng và Loại vàng, vào sổ bằng Thu gắn Đám tiệc trên Tài khoản vàng, đối chiếu theo số lượng (Epic 16).
  ```
- **FR-7:** thêm "vàng (FR-66)" vào danh sách loại. **FR-10:** "Riêng Tài khoản vàng (FR-66) tính theo giá trị quy đổi hiện hành (FR-67)."
- **FR-65:** sheet Khách mời thêm cột "Quà hiện vật" (Epic 15), "Vàng (số lượng)", "Loại vàng" (Epic 16).
- **§8:** thêm "Ngoại lệ có chủ đích (chủ sản phẩm, 08/12/2026): vàng (§4.18) có giá quy đổi và giá thị trường lấy tự động để biết giá trị; vẫn không tính lãi/lỗ, không biểu đồ giá, không cảnh báo giá."
- **§7:** đoạn về nguồn giá và điều khoản (§5 bên dưới).
- **§9.1:** `FR-62…FR-65 (Đám tiệc, Epic 15 sau Epic 14; …)` → `FR-62…FR-65 (Đám tiệc, Epic 15 sau Epic 14 — Vuong xác nhận 08/12; …), FR-66…FR-68 (vàng và giá thị trường, Epic 16 sau Epic 15; … [ASSUMPTION: thuộc P1])`.
- **§12:** Q-EV-3, Q-EV-4 đã giải; thêm Q-GOLD-1…Q-GOLD-4. **§13:** nhóm "Vàng và giá thị trường"; FR-11, FR-62, FR-64, §9.1 cập nhật.

### 4.2 Kiến trúc — `ARCHITECTURE-SPINE.md`

- **AD-31 (mới) — Vàng là tiền tệ hàng hoá; giá vàng và tỷ giá lấy tự động chỉ là gợi ý:**
  - Loại vàng = `currencies/{code}`, `code = XAU-<CHI|LUONG|GRAM>-<UUID v7>`, trường `kind: gold`, `label`, `unit`, `price_key?`, `fx_to_main`, `rate_source?`, `rate_source_at?`; chỉ Chủ hộ ghi (Loại vàng của Hộ; Loại vàng riêng của Thành viên ở vùng riêng, thêm sau, §8); mã, `kind`, `unit` bất biến; không xoá.
  - Số lượng vàng là `Money(minor, code)`; mọi bộ máy đa tiền tệ dùng lại; đổi đơn vị chỉ để hiển thị, chỉ trong `domain/money/`.
  - Tài khoản vàng: `accounts.type = gold`, chỉ sổ chung. Quỹ riêng bằng vàng: `type: fund` ở vùng riêng, `currency` là mã vàng (thêm sau quyết định Q-GOLD-4, §8).
  - Định giá: Số dư × tỷ giá hiện hành hiệu lực; báo cáo Thu/Chi theo `fx_to_main` đã lưu.
  - Ảnh chụp giá `market_prices/latest` (gốc, chỉ máy chủ ghi, người đã đăng nhập đọc); hình dạng `gold.{price_key}`, `fx.{ISO}`, `sources.{id}`; giá là chuỗi thập phân VND.
  - `refreshMarketPrices`: scheduled v2, `asia-southeast1`, mỗi 60 phút 07:00–22:00; adapter tải + `parse` thuần; khoá trong Secret Manager; nguồn lỗi giữ giá cũ; kiểm hợp lý (dương, `sell ≥ buy`, lệch > 15% vàng / 5% tỷ giá chờ lần chạy sau); công tắc `config/app.market_prices_enabled`; log có cấu trúc, cảnh báo Monitoring; không đọc dữ liệu Hộ, không `audit_log`.
  - `marketRateToMain` (đổi đơn vị, Tiền chính khác VND qua tỷ giá VND của Hộ, tỷ giá chéo, half-even 10 chữ số); vàng theo giá mua vào; tỷ giá theo giá mua chuyển khoản Vietcombank.
  - Áp dụng: mặc định gợi ý, Chủ hộ "Áp dụng" ghi `currencies/{code}` bằng repository và Rules của Story 7.8 (không qua `LedgerWriter`, vì không là collection sổ); hoặc `settings/currency.auto_apply_market_prices` → `effectiveRate(doc, quote, now)` (ảnh chụp ≤ 72 giờ và mới hơn lần đổi cuối của document thì thắng), không ghi gì.
  - Giao dịch cũ không bao giờ đổi; offline dùng cache; > 24 giờ "có thể đã cũ", > 72 giờ hết hiệu lực.
  - Rules, Đám tiệc (`gift_in_kind`, `gift_gold_*`, đối chiếu theo số lượng), nhập/xuất ("<tên Loại vàng> (<đơn vị>)"), MCP, test (file mẫu + `fetch` giả, không gọi nguồn thật).
- **AD-10:**
  ```
  OLD: - Số tiền là số nguyên có dấu theo đơn vị nhỏ nhất, kèm mã ISO 4217. Số chữ số thập phân là thuộc tính của tiền tệ.
  NEW: - Số tiền là số nguyên có dấu theo đơn vị nhỏ nhất, kèm mã tiền tệ: mã ISO 4217, hoặc mã vàng `XAU-<CHI|LUONG|GRAM>-<UUID v7>` của một Loại vàng (AD-31). Số chữ số thập phân là thuộc tính của tiền tệ, suy ra từ mã chỉ trong `domain/money/`: VND 0, mã ISO khác 2; vàng theo đơn vị (CHI 2, LUONG 3, GRAM 2).

  OLD: - Tỷ giá hiện hành của Hộ chỉ đổi bằng thao tác chủ động của Chủ hộ. Tỷ giá lấy tự động, nếu có, chỉ là gợi ý.
  NEW: - Tỷ giá hiện hành của Hộ (`currencies/{code}.fx_to_main`, kể cả giá quy đổi của Loại vàng) chỉ đổi bằng thao tác chủ động của Chủ hộ. Giá vàng và tỷ giá lấy tự động (AD-31) chỉ là gợi ý, trừ khi Chủ hộ đã bật "Tự áp dụng giá thị trường": khi đó tỷ giá hiện hành hiệu lực dùng để điền sẵn và định giá là kết quả của hàm thuần `effectiveRate` trong `domain/money/`, không ghi gì. Giao dịch đã lưu không bao giờ đổi tỷ giá.
  ```
- **AD-5:** thêm `refreshMarketPrices` vào danh sách P1 (chạy theo lịch). **AD-6:** `market_prices/*` vào danh sách chỉ máy chủ ghi. **AD-11:** gạch đầu dòng định giá Tài khoản vàng. **AD-15:** app không tự gọi nguồn giá; hàm lấy giá không đọc dữ liệu Hộ, không gửi dữ liệu người dùng. **AD-30:** `gift_in_kind?` (chỉ ghi chú) và `gift_gold_amount?` + `gift_gold_currency?` (Epic 16).
- Frontmatter `binds: [FR-1..FR-68, …]`; tên tính năng `market_prices`; Stack thêm `fast-xml-parser` (ghim ở Story 16.3); đường dẫn `market_prices/latest`, `currencies` (Loại vàng), `settings/currency`; ER (CURRENCY, MARKET_PRICES); cây `functions/src/market-prices/`; Capability map; Deferred "Nguồn tỷ giá" đã chốt.

### 4.3 UX — `EXPERIENCE.md`, `DESIGN.md`

- **Bề mặt mới:** S52 Chi tiết Tài khoản vàng (biến thể S26), S53 Sheet Cập nhật giá, S54 Form Loại vàng. S23 "Tiền tệ phụ" → **"Tiền tệ và vàng"**; S25 thêm loại Vàng; quyết định vị trí A thêm Loại vàng và Cập nhật giá.
- **§Vàng và giá thị trường (mới):** hàng vàng ở S24/Home, tạo Tài khoản vàng, S54, S52, S11 với vàng (`quantity-input`, "Giá quy đổi", Mua/Bán vàng, "Dùng giá thị trường"), S53, dải giá mới trên S24 (chỉ Chủ hộ, bỏ qua được), S23, độ tươi và offline, quà hiện vật và vàng mừng ở Đám tiệc, quyền, trình đọc màn hình.
- **HV-4:** dòng Cài đặt và Thu/Chi nói tới giá thị trường và S53.
- **S51:** `… → Hình thức nhận → Ghi chú` → `… → Hình thức nhận → Quà hiện vật (chỉ ghi chú; từ Epic 16 thêm "Mừng vàng") → Ghi chú`.
- **Riêng tư:** thêm dòng Tài khoản vàng, Loại vàng, giá thị trường.
- **UX-Q31** (dải giá mới trên S24), **UX-Q32** (icon `toll`); dòng Sổ giả định.
- **DESIGN §Components:** nhóm "Vàng và giá thị trường (S52–S54)": `gold-account-row`, `quantity-input`, `price-freshness`, `price-update-banner`, `price-update-sheet`, bổ sung `guest-row` (icon `redeem`, vàng mừng). **Frontmatter không đổi** (không token màu, chữ mới; không màu vàng kim).

### 4.4 AGENTS.md — đề xuất, Vuong sửa tay (không sửa trong thay đổi này) — đã áp khi gộp 08/12/2026

```
Section: Conventions that differ from defaults — dòng tiền

OLD: - Money is a signed integer in the currency's minor unit plus an ISO 4217 code, never `double`; FX rates are decimal strings (`fx_to_main`, `to_fx_to_main`) converted only by the `domain/money/` function.
NEW: - Money is a signed integer in the currency's minor unit plus a currency code, never `double`. The code is an ISO 4217 code or a gold code `XAU-<CHI|LUONG|GRAM>-<uuid v7>` (spine AD-31); minor digits come from the code, only in `domain/money/` (gold: CHI 2, LUONG 3, GRAM 2). FX rates and gold prices are decimal strings (`fx_to_main`, `to_fx_to_main`) converted only by the `domain/money/` functions. Market prices (`market_prices/latest`) are suggestions; only the owner's action (Apply, or the auto-apply setting read through `effectiveRate`) changes a household's current rate, and stored transactions never change.
```

```
Section: Conventions that differ from defaults — dòng "Terms:"

OLD: … Định kỳ = recurring, Trả góp = installment.
NEW: … Định kỳ = recurring, Trả góp = installment, Tài khoản vàng = gold account, Loại vàng = gold type, Giá quy đổi = conversion price, Giá thị trường = market price.
```

Và trong "Where things are": thêm `functions/src/market-prices/` và `lib/domain/money/` vào danh sách "Before editing …", đọc kèm AD-10 và AD-31 `[ASSUMPTION]`. Cùng lúc áp đề xuất AGENTS.md của Epic 15 (sprint-change-proposal-2026-12-08-party-book.md §4.4) nếu chưa áp.

### 4.5 Epic 16 — `epics.md`

| Story | Tiêu đề | Nội dung chính | Test |
|---|---|---|---|
| 16.1 | Vàng là một tiền tệ: Loại vàng, mã vàng và định giá trong lõi | đọc mã, `minorDigitsOf`, đổi đơn vị; Loại vàng trong `currencies`; `accounts.type gold`; định giá; `LedgerWriter` với mã vàng; nhập/xuất; MCP | unit, contract (memory + Emulator), Rules, Functions (MCP), round-trip |
| 16.2 | Tài khoản vàng: tạo, xem và ghi Giao dịch bằng vàng | S25 loại Vàng, S54, `gold-account-row`, S52, S11 `quantity-input` + Giá quy đổi, Mua/Bán vàng, dòng Sổ, S23 Tiền tệ và vàng; Quỹ riêng bằng vàng (§8) | widget, golden, contract, Rules, `integration_test` |
| 16.3 | Hàm lấy giá vàng và tỷ giá theo lịch, ảnh chụp giá dùng chung | chọn nguồn + điều khoản (Q-GOLD-1), `refreshMarketPrices`, adapter + `parse` thuần, kiểm hợp lý, giữ giá cũ, công tắc, Monitoring, Rules `market_prices`, `MarketPricesRepository` | Functions (file mẫu, `fetch` giả, Emulator), Rules, contract |
| 16.4 | Áp dụng giá mới cho vàng và tỷ giá: gợi ý, Áp dụng, Tự áp dụng | `marketRateToMain`, `effectiveRate`, dải giá mới, S53, ghi `currencies`, `auto_apply_market_prices`, "Dùng giá thị trường", độ tươi | unit, Rules, golden, `integration_test` (ảnh chụp ghi sẵn trên Emulator) |
| 16.5 | Vàng mừng ở Đám tiệc vào Tài khoản vàng | `gift_gold_*`, S51 "Mừng vàng", `eventTotals` theo số lượng, đối chiếu + "Ghi phần vàng chênh vào sổ", Excel cột vàng | unit, Rules, round-trip, `integration_test` |

### 4.6 Epic 15 — `epics.md` (sửa nhỏ)

- Đầu epic: thêm quyết định (4) cả Hộ kể cả Người xem thấy, (5) chạy sau Epic 14, (6) quà hiện vật chỉ ghi chú, vàng vào Tài khoản vàng ở Story 16.5; UX-DR464.
- **15.1:** `EventGuest` thêm `giftInKind?` (≤ 200); Rules từ chối `gift_in_kind` sai kiểu hay quá 200; unit test quà không vào tổng.
- **15.4:** S51 thêm ô Quà hiện vật; AC mới: chú thích "Chỉ ghi chú, không tính vào Tiền mừng", `guest-row` icon `redeem`, không vào tổng nào, Tra cứu Khách mời hiện quà.
- **15.6:** sheet Khách mời thêm cột "Quà hiện vật".
  ```
  OLD: … → Tổng quan có Lời/Lỗ và biểu đồ → …
  NEW: … → Tổng quan có Thu, Chi, Tổng và biểu đồ → …
  ```
  (chỗ sót của lần sửa "không lời/lỗ" trước; trái với AC quét ARB của 15.5.)

### 4.7 sprint-status.yaml

Sinh bằng `sprint_plan.py generate`: thêm `epic-16: backlog`, `16-1-…` tới `16-5-…` `backlog`, `epic-16-retrospective: optional`; 138 mục cũ giữ nguyên; Epic 15 không đổi key.

## 5. Nguồn giá: ứng viên, điều khoản, độ tin cậy

Kiểm sơ bộ ngày 08/12/2026 qua tìm kiếm web; **chưa gọi thử endpoint nào, chưa đọc đủ điều khoản**. Story 16.3 bắt đầu bằng việc kiểm lại và ghi kết quả vào spec.

| Nguồn | Dữ liệu | Hình thức | Điều khoản, độ tin cậy | Đề xuất |
|---|---|---|---|---|
| SJC (sjc.com.vn) | Vàng miếng SJC, nhẫn SJC 99,99 theo vùng | Bảng giá trên web; trước đây có feed XML; không có API công bố | Không thấy điều khoản cho phép dùng lại; định dạng trang đã đổi nhiều lần | Nguồn chính cho vàng **nếu** xin được phép hoặc điều khoản cho phép; adapter riêng, dễ hỏng |
| PNJ, DOJI, Bảo Tín Minh Châu | Vàng miếng, nhẫn, trang sức | Bảng giá web; một số endpoint JSON/XML không công bố (BTMC có API cần khoá) | Không công bố điều khoản dùng lại; endpoint không chính thức có thể đổi hay chặn | Dự phòng; chỉ dùng khi có phép bằng văn bản |
| VNAppMob (vapi.vnappmob.com) | Giá vàng SJC, DOJI, PNJ; tỷ giá Vietcombank (bên thứ ba gom lại) | API JSON, cần khoá tự xin, hết hạn sau 15 ngày | Dịch vụ cộng đồng, không cam kết; dữ liệu là của nơi bán | Chỉ để thử trên `dev`; không dùng trên `prod` |
| Vietcombank | Tỷ giá mua tiền mặt, mua chuyển khoản, bán | Bảng tỷ giá công khai (trang XML `pXML.aspx` trên portal, theo bên thứ ba) | Giá bán lẻ của ngân hàng, không phải tỷ giá trung tâm; không thấy điều khoản API | Nguồn chính cho tỷ giá (mua chuyển khoản), kiểm điều khoản |
| ExchangeRate-API, bản Open Access (open.er-api.com) | Tỷ giá trung bình hằng ngày, nhiều tiền tệ | JSON, không cần khoá, giới hạn tần suất | Bắt buộc ghi công ("Rates By Exchange Rate API" kèm link); cập nhật một lần mỗi ngày; theo bên thứ ba thì không được phân phối lại dữ liệu | Dự phòng cho tỷ giá; ghi công ở S53; cần đọc điều khoản về việc lưu và hiển thị cho người dùng |
| Ngân hàng Nhà nước (tỷ giá trung tâm) | USD trung tâm | Trang web | Dữ liệu công khai của cơ quan nhà nước | Tham khảo; không phải giá giao dịch |

**Ghi chú pháp lý, điều khoản** (không phải ý kiến pháp lý):
- Đọc tự động (scraping) một trang không có API công bố có thể trái điều khoản sử dụng của trang, kể cả khi dữ liệu xem được công khai. Trước khi bật trên `prod`: đọc điều khoản và `robots.txt` của từng nguồn; nếu không rõ thì xin phép bằng văn bản (email cho bộ phận truyền thông của nơi bán); giữ bằng chứng trong repo docs.
- Tần suất thấp (mỗi giờ, một request mỗi nguồn), User-Agent rõ ràng không mang dữ liệu người dùng, tôn trọng `Retry-After`, không vượt rào cản kỹ thuật (đăng nhập, CAPTCHA).
- Hiển thị nguồn và ghi công cạnh giá; ghi "Giá tham khảo, không phải giá giao dịch".
- OurMoney không bán hay phân phối lại giá: giá chỉ hiện trong app của Hộ để định giá tài sản của chính họ. Điều khoản của từng nguồn vẫn có thể cấm cả việc này.
- Khi chưa có nguồn hợp lệ, Epic 16 vẫn dùng được: giá nhập tay (16.1, 16.2) không cần nguồn; 16.3/16.4 có thể chạy trên `dev` và để `config/app.market_prices_enabled = false` trên `prod`.

Nguồn tra cứu: [VNAppMob Gold Price API](https://vapi-vnappmob.readthedocs.io/en/latest/gold.html), [VNAppMob Exchange Rate API v2](https://vapi-vnappmob.readthedocs.io/en/latest/exchange_rate.v2.html), [AllRatesToday — Vietcombank exchange rate API](https://allratestoday.com/blog/vietcombank-exchange-rate-api/), [ExchangeRate-API — Open Access Endpoint](https://www.exchangerate-api.com/docs/free).

## 6. Bàn giao

- **Phạm vi:** Moderate — thêm một epic, đổi một quy tắc nền (tiền) có kiểm soát; không cần replan.
- **Vuong:** đã trả lời Q-GOLD-1…4 và duyệt giả định 5–8 (§7, §8); AGENTS.md đã sửa theo §4.4 khi gộp; còn: kiểm điều khoản hoặc xin phép từng nguồn trước khi bật trên `prod` (Story 16.3), duyệt giả định 9–13 và các giả định mới của Quỹ riêng bằng vàng (§8); quyết thứ tự nếu muốn vàng trước Đám tiệc.
- **Dev loop (`run_epic.sh 16`, có thể `--batch`):** sau Epic 15. Trước khi sửa `lib/domain/money/`, `firestore.rules`, `lib/data/firestore/`, `functions/` đọc AD-3…AD-6, AD-10, AD-12, AD-20…AD-22, AD-30, AD-31. Deploy `refreshMarketPrices` lên `dev` được phép sẵn; bật trên `prod` là "Ask Vuong".
- **Tiêu chí xong:** một Hộ có Tài khoản vàng theo chỉ, mua/bán/nhận vàng đúng số lượng và giá trị; đổi giá không đổi báo cáo cũ; ảnh chụp giá trên Emulator tới S52/S53 và Áp dụng, Tự áp dụng chạy đúng; mọi test Functions chạy không cần mạng; Rules có test cho mọi điều kiện của AD-31; UJ-7 có vàng chạy đầu cuối (16.5).
- **Đánh số khi gộp nhánh:** đã làm ngày 08/12/2026, xem "Đánh số lại khi gộp 08/12/2026" ở đầu tài liệu.

## 7. Giả định và câu hỏi cho Vuong

1. ~~**Q-GOLD-1 — Nguồn giá:** đề xuất tỷ giá Vietcombank + ExchangeRate-API dự phòng; vàng từ bảng giá SJC + một nơi bán dự phòng, chỉ sau khi kiểm điều khoản/xin phép (§5). Đồng ý, hay chỉ dùng giá nhập tay cho tới khi có nguồn hợp lệ?~~ — **Đã quyết (Vuong xác nhận 08/12):** đồng ý như đề xuất: tỷ giá Vietcombank, ExchangeRate-API dự phòng; vàng từ bảng giá SJC + một nơi bán dự phòng, mỗi nguồn chỉ bật sau khi kiểm điều khoản sử dụng hoặc xin được phép; giá nhập tay luôn dùng được.
2. ~~**Q-GOLD-2 — Giá nào để định giá vàng:** giá **mua vào** của nơi bán (số tiền nhận được nếu bán; mặc định), giá bán ra, hay trung bình?~~ — **Đã quyết (Vuong xác nhận 08/12):** giá **mua vào** của nơi bán.
3. ~~**Q-GOLD-3 — Biểu đồ tài sản ròng:** định giá vàng ở mọi điểm theo giá hôm nay (mặc định) hay lưu lịch sử giá theo ngày?~~ — **Đã quyết (Vuong xác nhận 08/12):** giá hôm nay ở mọi điểm, không lưu lịch sử giá.
4. ~~**Q-GOLD-4 — Quyền:** Tài khoản vàng chỉ ở sổ chung, Loại vàng chỉ Chủ hộ tạo (mặc định). Cần Quỹ riêng bằng vàng không?~~ — **Đã quyết (Vuong xác nhận 08/12):** **đổi so với đề xuất: có Quỹ riêng bằng vàng.** Tài khoản vàng vẫn ở sổ chung. **Bổ sung cùng ngày (Vuong xác nhận 08/12):** mọi Thành viên tạo được Loại vàng cho Quỹ riêng của chính mình (Loại vàng riêng, ở vùng riêng, chỉ người đó thấy); Loại vàng của Hộ (dùng cho Tài khoản vàng) vẫn chỉ Chủ hộ tạo, sửa. Chi tiết ở §8.
5. ~~**"Tính là khoản riêng"** hiểu là một tài sản riêng (dòng riêng, nhóm "Vàng"), không phải Quỹ riêng `[ASSUMPTION]`.~~ — **Đã quyết (Vuong xác nhận 08/12):** như đề xuất (vàng riêng của một người thì dùng Quỹ riêng bằng vàng, §8).
6. ~~**Tự áp dụng giá thị trường** là cài đặt của Hộ, mặc định tắt; khi bật, giá nhập tay của Chủ hộ dùng tới khi có giá thị trường mới hơn `[ASSUMPTION]`.~~ — **Đã quyết (Vuong xác nhận 08/12):** như đề xuất.
7. ~~**Tần suất** mỗi giờ 07:00–22:00; giá > 24 giờ "có thể đã cũ", > 72 giờ không tự áp dụng; giá lệch > 15% (vàng) / 5% (tỷ giá) chờ lần chạy sau `[ASSUMPTION]`.~~ — **Đã quyết (Vuong xác nhận 08/12):** như đề xuất.
8. ~~**Đơn vị nhỏ:** chỉ 0,01 (1 ly), lượng 0,001, gram 0,01; đơn vị của Loại vàng không đổi sau khi tạo `[ASSUMPTION]`.~~ — **Đã quyết (Vuong xác nhận 08/12):** như đề xuất.

Còn là giả định, chờ Vuong: 9–13 dưới đây và các giả định mới của Quỹ riêng bằng vàng ở §8.
9. **Tỷ giá:** giá mua chuyển khoản Vietcombank `[ASSUMPTION]`.
10. **Không lãi/lỗ** khi bán vàng; Tài khoản vàng không bật Chuyển khoản tính như Chi `[ASSUMPTION]`.
11. **Epic 16 sau Epic 15**, thuộc P1 `[ASSUMPTION: thuộc P1]`.
12. **UX-Q31** dải giá mới trên S24 chỉ cho Chủ hộ, bỏ qua được; **UX-Q32** icon `toll` `[ASSUMPTION]`.
13. Hộ có Tiền chính khác VND chỉ có gợi ý giá vàng khi có VND là Tiền tệ phụ `[ASSUMPTION]`.

## 8. Quyết định của Vuong (08/12/2026) và cách áp

Vuong trả lời §7 ngày 08/12/2026: Q-GOLD-1, Q-GOLD-2, Q-GOLD-3 và giả định 5–8 chấp nhận như đề xuất; **Q-GOLD-4 đổi**: cho phép Quỹ riêng bằng vàng. Cùng ngày Vuong bổ sung: mọi Thành viên tạo được Loại vàng cho Quỹ riêng của mình, không chỉ Chủ hộ. Loại vàng của Hộ (dùng cho Tài khoản vàng ở sổ chung) vẫn chỉ Chủ hộ tạo, sửa.

**Quỹ riêng bằng vàng — cách hiểu đã áp vào tài liệu:**
- Chủ hộ và Người ghi (Người xem, Người ghi tạm khoá không, như mọi Quỹ riêng) tạo Quỹ riêng (FR-13, HV-19) có tiền tệ là **một Loại vàng của Hộ** hoặc **một Loại vàng riêng** do chính mình tạo: `type: fund` ở `households/{hid}/private/{membership_id}/accounts`, `currency` là mã vàng. Số dư là số lượng vàng; Thu/Chi vàng, mua/bán vàng, điều chỉnh số dư như Tài khoản vàng.
- **Loại vàng riêng:** document `households/{hid}/private/{membership_id}/currencies/{code}`, cùng trường và cùng dạng mã `XAU-<CHI|LUONG|GRAM>-<UUID v7>` như Loại vàng của Hộ; tạo ngay trong form Quỹ riêng ("Tạo Loại vàng riêng…" mở S54 biến thể riêng); ghi qua `LedgerWriter` như mọi collection vùng riêng; tên, đơn vị, giá và số lượng chỉ membership đó đọc được, Chủ hộ không ngoại lệ; không ở S23, S53, S51 hay bất kỳ document sổ chung nào.
- **Định giá** dùng giá quy đổi hiện hành hiệu lực của Loại vàng của Quỹ: Loại vàng của Hộ đọc từ sổ chung (`currencies/{code}`, `effectiveRate`), Loại vàng riêng đọc từ vùng riêng; chỉ đọc giá, không ghi gì ra sổ chung.
- **Mã vàng riêng không ra sổ chung:** Chuyển khoản từ sổ chung vào Quỹ ghi tiền tệ phía nguồn và Đích `pf:`; mã vàng phía đích, `to_amount`, `to_fx_to_main` chỉ nằm trong `transfer_side` ở vùng riêng. Rules ở sổ chung chỉ nhận mã vàng của Hộ; contract test kiểm document sổ chung không mang mã hay tên Loại vàng riêng.
- **Riêng tư không đổi:** chỉ chủ Quỹ thấy tên, số lượng, giá trị và Thu/Chi bên trong; Chủ hộ không có ngoại lệ; tổng tài sản, tài sản ròng, biểu đồ, Báo cáo, file xuất, MCP của người khác không gồm nó; Chuyển khoản vào/ra hiện "Quỹ riêng của <tên>". Chỉ `LedgerWriter` chọn vùng và đặt bí danh `pf:` (AD-3, AD-4, AD-20); Rules vùng riêng giữ nguyên, chỉ `isCurrency` của vùng riêng nhận thêm mã vàng.
- **Giả định mới, chờ Vuong** `[ASSUMPTION]`: Quỹ riêng bằng vàng không làm Quỹ nhận mặc định (Chuyển khoản người khác gửi vào "Quỹ riêng của <tên>" luôn vào Quỹ bằng tiền; `private_receiving_currency` không bao giờ là mã vàng); `type: gold` ở vùng riêng bị từ chối; không có Quỹ chung bằng vàng (vàng ở sổ chung là Tài khoản vàng); chi tiết Quỹ riêng bằng vàng dùng đầu màn S52.
- **Giả định của Loại vàng riêng, chờ Vuong** `[ASSUMPTION]`: giá chỉ đổi bằng tay (nhập tay hoặc "Áp dụng" giá thị trường của `price_key` ở chi tiết Quỹ), không có Tự áp dụng và Tự áp dụng của Hộ không áp cho nó; không xoá được, mất cùng vùng riêng khi membership kết thúc; không hiện ở S23; Quỹ có Loại vàng riêng chỉ chuyển ra tới Quỹ riêng khác của chính mình (muốn ra sổ chung thì bán vàng sang Quỹ riêng bằng tiền trước), để mã vàng riêng không phải ghi ra sổ chung; Rules ở sổ chung kiểm mã vàng là của Hộ bằng `exists()` (thêm một lần đọc); nhập file khớp tên với Loại vàng của Hộ trước, rồi Loại vàng riêng của người nhập; câu chữ chú thích S54 biến thể riêng. (Giả định cũ "Hộ chưa có Loại vàng thì Người ghi nhờ Chủ hộ thêm" đã bỏ: "Tạo Loại vàng riêng…" luôn có.)

**Đã sửa theo quyết định:**
- **PRD:** §3 (Tài khoản vàng), FR-10, FR-11, FR-13 (tiền tệ của Quỹ), FR-66 (Quyền, Quỹ riêng bằng vàng), FR-67 (giá mua vào, biểu đồ theo giá hôm nay, định giá Quỹ riêng bằng vàng), FR-68 (nguồn, bỏ `[ASSUMPTION]` ở tần suất, tự áp dụng, ngưỡng), §7 (nguồn đã chọn), §12 (đóng Q-GOLD-1…4), §13.
- **Spine:** AD-3 (vùng riêng có Quỹ riêng bằng vàng), AD-11, AD-31 (Quỹ riêng bằng vàng, định giá, nguồn, Rules), Deferred.
- **EXPERIENCE.md:** §Vàng và giá thị trường (Quỹ riêng bằng vàng, Quyền), HV-19 (form Quỹ riêng), bảng riêng tư, Sổ giả định. **DESIGN.md:** `gold-account-row` với `private-fund-badge` (văn xuôi; frontmatter không đổi).
- **Bổ sung Loại vàng riêng (commit sau):** PRD §3 (Loại vàng của Hộ / riêng), FR-13, FR-66, FR-67, §12, §13; spine AD-3 (vùng riêng có `currencies`), AD-10, AD-31 (Loại vàng riêng, mã vàng riêng không ra sổ chung, Rules), đường dẫn Firestore; EXPERIENCE.md (S54 biến thể riêng, form Quỹ riêng, chi tiết Quỹ, Quyền, bảng riêng tư, Sổ giả định), DESIGN.md (S54 biến thể riêng); epics.md FR-66, UX-DR459, đầu Epic 16, Story 16.1 (AC tạo Loại vàng riêng qua `LedgerWriter`, Rules sổ chung chỉ nhận mã của Hộ, nhập/xuất, MCP), Story 16.2 ("Tạo Loại vàng riêng…", Chuyển khoản không lộ mã riêng, Rules vùng riêng cho Loại vàng riêng, `integration_test`), 16.4 (Áp dụng giá cho Loại vàng riêng), 16.5 (Khách mời chỉ dùng Loại vàng của Hộ).
- **epics.md:** FR-66…FR-68 inventory, quy tắc tiền, UX-DR459, UX-DR463, Epic List, đầu Epic 16 (quyết định), Story 16.1 (Rules, định giá), **Story 16.2 (AC mới cho Quỹ riêng bằng vàng: tạo qua `LedgerWriter` vào vùng riêng, hiện với chủ Quỹ, ẩn với người khác kể cả Chủ hộ, Chuyển khoản qua bí danh `pf:`, test Rules vùng riêng, `integration_test`)**, Story 16.3, 16.4, 16.5. Không đổi tiêu đề story, nên `sprint-status.yaml` không đổi.
