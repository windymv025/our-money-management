# Sprint Change Proposal — Danh mục phổ biến và xoá Danh mục

- **Ngày:** 07/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt hai quyết định chính (Vuong, 07/12/2026: §1); các điểm còn lại là giả định, cần Vuong xác nhận (§6). Đã áp dụng vào PRD, spine, EXPERIENCE.md, epics.md, `sprint-status.yaml`.
- **Phân loại:** Moderate (thêm 2 story vào Epic 3; sửa PRD FR-12, thêm AD-27 vào spine, thêm HV-22 vào EXPERIENCE; không đổi phạm vi MVP)

## 1. Tóm tắt vấn đề

**Nguồn:** yêu cầu của chủ sản phẩm khi dùng bản web trên `dev` (07/12/2026). Loại: yêu cầu mới từ người dùng.

**Bằng chứng (code trên `main`, 7dd6b02):**

- Command `createHousehold` (`functions/src/commands/create_household.ts`) ghi 18 Danh mục mặc định (13 Chi gồm "Phí", 5 Thu) từ `default_categories.ts`, có icon Phosphor (Story 4.9), ID UUID v7.
- Danh mục chỉ là document sổ từ 02/12/2026 (Story 3.6). Hộ của Vuong tạo trước đó nên **không có Danh mục nào**; app không có cách nào thêm lại bộ mặc định ngoài gõ tay từng cái.
- FR-12 chỉ cho ẩn Danh mục. Rules `categories` có `allow delete: if false` và comment "the app only hides a category"; `docs/firebase-environments.md` ghi "it never deletes one".
- Money Manager 4.13.3: tài liệu của dự án không ghi cách Money Manager xoá Danh mục có Giao dịch → **chưa rõ**, cần kiểm tra trên máy đang dùng MM. Quyết định của chủ sản phẩm thắng dù MM làm khác.

**Quyết định của chủ sản phẩm (07/12/2026):**

1. **Danh mục phổ biến:** Hộ đang dùng (kể cả Hộ cũ) có danh sách ngắn Danh mục Thu/Chi phổ biến có icon; Chủ hộ chạm để thêm một, hoặc "thêm tất cả cái còn thiếu"; không bao giờ tạo trùng; offline-first qua `LedgerWriter`.
2. **Xoá Danh mục:** Danh mục chưa có Giao dịch thì xoá ngay (sau xác nhận); Danh mục đã có Giao dịch thì phải chọn một Danh mục khác cùng loại để nhận các Giao dịch đó, rồi mới xoá, để báo cáo vẫn đúng.

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story kích hoạt | [x] | Không có story kích hoạt; phản hồi khi dùng bản dev (Hộ cũ không có Danh mục) |
| 1.2 Vấn đề cốt lõi | [x] | Yêu cầu mới: thêm Danh mục phổ biến cho Hộ có sẵn; xoá Danh mục có chuyển Giao dịch |
| 1.3 Bằng chứng | [x] | Xem §1 |
| 2.1 Epic hiện tại | [x] | Pipeline đang chạy Epic 8 → 14; không đổi phạm vi các epic đó |
| 2.2 Thay đổi cấp epic | [x] | Epic 3 (chủ của FR-12) thêm Story 3.17, 3.18 |
| 2.3 Epic tương lai | [x] | Epic 8 (định kỳ), Epic 10 (Ngân sách), Epic 14 (MCP) đọc `category_id`: được che bởi quy tắc giải ở `LedgerStore` (AD-27), không cần sửa story của chúng; Epic 9 (nhập) chỉ ánh xạ vào Danh mục chưa xoá |
| 2.4 Epic thừa / epic mới | [N/A] | Không |
| 2.5 Thứ tự epic | [x] | Chạy `run_epic.sh 3 --batch` giữa hai epic của pipeline, càng sớm càng tốt (xem §5) |
| 3.1 PRD | [!] | FR-12 (thêm xoá, Danh mục phổ biến), FR-44, §13 danh sách giả định |
| 3.2 Kiến trúc | [!] | AD-7 (ID Danh mục phổ biến), AD-6 (bất biến AD-27), AD-27 mới, cây Firestore, bản đồ năng lực |
| 3.3 UX | [!] | EXPERIENCE: S30, §Bề mặt kiểu cài đặt, 2 trạng thái mới, HV-22. DESIGN.md: không cần component mới (dùng `bottom-sheet`, `segmented-tabs`, `confirm-dialog`, `picker-sheet`, `empty-state`, `category-icon`) |
| 3.4 Tài liệu khác | [!] | `docs/firebase-environments.md` (mô hình `categories`) sửa trong Story 3.18; golden mới; Rules tests |
| 4.1 Điều chỉnh trực tiếp | [x] | Khả thi, chọn. Công sức vừa, rủi ro thấp–vừa |
| 4.2 Rollback | [N/A] | Không có gì cần hoàn tác |
| 4.3 Xem lại MVP | [N/A] | MVP không đổi |

### Epic và story

- **Epic 3** (mọi story đã xong, epic vẫn `in-progress`): thêm **Story 3.17 "Danh mục phổ biến cho mọi Hộ"** và **Story 3.18 "Xoá Danh mục và chuyển Giao dịch sang Danh mục khác"**. Không đụng 3.1–3.16.
- **Epic 8, 10, 14** (backlog, pipeline đang chạy theo thứ tự): không sửa AC. Story 3.18 đặt quy tắc giải ở `LedgerStore` nên quy tắc định kỳ, Ngân sách, đề xuất AI tự thấy Danh mục hiệu lực; AC của 3.18 nói rõ: thực thể nào đã có trong code lúc làm 3.18 thì phải được giải, MCP đã có thì sửa luôn.
- **Epic 9** (nhập file): bước ánh xạ Danh mục chỉ dùng Danh mục chưa xoá — đã đúng theo cách đọc của `LedgerStore`, không cần sửa.

### Tài liệu

- **PRD:** FR-12 viết lại câu mở đầu, thêm hai khối "Danh mục phổ biến" và "Xoá Danh mục"; FR-44 thêm một câu; §13 dòng FR-12.
- **Spine:** AD-7 thêm trường hợp UUID v5 cho Danh mục phổ biến; AD-6 thêm AD-27 vào danh sách bất biến Rules kiểm; **AD-27 mới**; cây Firestore dòng `categories`; bản đồ năng lực; `updated`.
- **EXPERIENCE.md:** S30; §Bề mặt kiểu cài đặt; §State thêm "Trống: Hộ chưa có Danh mục của một loại" và "Danh mục đã xoá"; **HV-22**.
- **epics.md:** bản sao FR-12; UX-DR414, UX-DR415; dòng UX-DR/kiến trúc của Epic 3; FR Coverage FR-12; thứ tự phụ thuộc AD; Story 3.17, 3.18.
- **sprint-status.yaml:** thêm `3-17-…`, `3-18-…` ở `backlog` (qua `bmad-sprint-planning`); `epic-3` vẫn `in-progress`. Giữ nguyên `last_updated` để giảm xung đột với nhánh của pipeline.

### Kỹ thuật

- `functions/src/commands/category_presets.json` thành nguồn duy nhất của bộ phổ biến (= bộ mặc định); `createHousehold` đọc file này và chuyển sang ID UUID v5 + `preset_key`; app có danh sách hằng Dart, một test Flutter so với file JSON.
- `categories` thêm `preset_key` và `replaced_by`; Rules + test Rules; `LedgerWriter` đếm 1 tra cứu cho mỗi document xoá có `replaced_by`.
- Hàm domain thuần `effectiveCategoryId`, áp một lần trong `LedgerStore`.
- Không có Command mới, không có job ghi lại hàng loạt.

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp (Direct Adjustment):** hai story mới trong Epic 3, cùng các sửa tài liệu ở §4.

### Danh mục phổ biến — chọn một nguồn, ID xác định cộng so tên

- **Danh sách = bộ mặc định hiện có (18 Danh mục)**, một nguồn duy nhất là file JSON trong `functions/`. Lý do: bộ mặc định đã là "danh sách ngắn Danh mục phổ biến có icon"; một nguồn thì Hộ mới và Hộ cũ giống nhau, sửa một chỗ. Functions chỉ deploy thư mục `functions/`, nên file phải nằm trong đó; Flutter giữ danh sách hằng (tree-shake icon, không đọc asset bất đồng bộ) và test đọc file JSON từ đĩa để giữ hai bên khớp. Phương án bị loại: hai danh sách TS và Dart không có test (lệch dần); asset Flutter trỏ vào `functions/` (đọc bất đồng bộ, nối hai gói build).
- **Không trùng:** ID UUID v5 `(hid, category-preset:{kind}:{key})` theo AD-7 (mục "bản ghi hệ thống mỗi Hộ có đúng một"), nên hai máy offline vẫn ra một document (Rules từ chối lần tạo trùng, `LedgerWriter` coi là thành công, AD-12). Hộ cũ có Danh mục ID v7 hoặc tự gõ: so `kind` + tên chuẩn hoá (vi hoặc en) và `preset_key`. Danh mục đang ẩn tính là đã có, có nút "Hiện lại".

### Xoá Danh mục — tham chiếu chuyển (`replaced_by`), giải khi đọc

Xoá là xoá mềm Danh mục (và các con) trong **một** batch nhỏ, ghi `replaced_by = <Danh mục nhận>`. Không ghi lại Giao dịch. `LedgerStore` giải `category_id` qua chuỗi `replaced_by` một lần khi dựng entity, nên mọi màn, báo cáo, Ngân sách, tìm/lọc, file xuất thấy Danh mục nhận.

So với ghi lại từng Giao dịch (client hàng loạt hoặc Command):

| Tiêu chí | Ghi lại từng Giao dịch | `replaced_by` (chọn) |
|---|---|---|
| Thu/Chi trong Quỹ riêng người khác | Chủ hộ không đọc/ghi được (AD-3); Command ghi hộ vào vùng riêng phá nguyên tắc "Chủ hộ không có ngoại lệ" | Mỗi người tự giải trong `LedgerStore` của mình |
| Offline | > 100 Giao dịch cần mạng (AD-25); Command luôn cần mạng (AD-5) | Một batch nhỏ, chạy offline |
| Giao dịch ghi offline vào Danh mục cũ, đồng bộ sau | Mồ côi, cần quét lại | Tự giải |
| Giới hạn batch / Lịch sử sửa | Hàng nghìn lần ghi + hàng nghìn mục Lịch sử sửa, chia batch theo 20 tra cứu, có thể dừng giữa chừng | Không |
| Hoàn tác | Phải ghi lại lần nữa | `restore` một batch, mọi thứ trở lại |
| Cái giá | — | Mọi chỗ đọc phải đi qua `LedgerStore` (đã là quy tắc của AD-2); mã phía máy chủ (MCP) phải áp cùng quy tắc |

Giao dịch, Mẫu, quy tắc định kỳ trỏ tới Danh mục đã xoá được "sửa dần": lần sửa sau `LedgerWriter` ghi ID hiệu lực.

- **Công sức:** Story 3.17 vừa (JSON + Command + domain + sheet + Rules); Story 3.18 vừa (domain + `LedgerStore` + 2 màn + Rules + MCP nếu đã có).
- **Rủi ro:** thấp–vừa. (1) Pipeline đang làm Epic 8–14 trên nhánh riêng, có thể sửa cùng file (`LedgerStore`, `firestore.rules`, `sprint-status.yaml`) → chạy Epic 3 giữa hai epic, không song song. (2) Nếu Epic 14 (MCP) làm trước 3.18 thì 3.18 phải sửa luôn MCP (AC đã có). (3) Story chạy trước khi PR tài liệu này merge sẽ không thấy AD-27 — merge PR này trước khi chạy Epic 3.
- **Ảnh hưởng tiến độ:** thêm 2 story; không đổi mốc khác.

## 4. Đề xuất sửa chi tiết

Văn bản đầy đủ đã áp vào từng file; dưới đây là trước/sau của các chỗ chính.

### 4.1 PRD — FR-12, FR-44, §13

```
Section: #### FR-12: Danh mục — câu mở đầu
OLD:
Chủ hộ có thể tạo, sửa, ẩn, sắp xếp Danh mục Thu/Chi hai cấp (cha/con). Hộ mới có bộ Danh mục mặc định theo ngôn ngữ của người tạo Hộ (FR-44).
NEW:
Chủ hộ có thể tạo, sửa, ẩn, xoá, sắp xếp Danh mục Thu/Chi hai cấp (cha/con). Hộ mới có bộ Danh mục mặc định theo ngôn ngữ của người tạo Hộ (FR-44); Hộ nào cũng thêm được Danh mục phổ biến từ bộ này về sau.
```

```
Section: FR-12, sau gạch "Danh mục đã ẩn…"
NEW (thêm):
- **Danh mục phổ biến** (quyết định của chủ sản phẩm, 07/12/2026): … danh sách = bộ mặc định (một nguồn); "Đã có" khi cùng loại và trùng tên chuẩn hoá (vi hoặc en), hoặc đã thêm từ danh sách (kể cả đã đổi tên, đang ẩn); hai máy offline vẫn ra một Danh mục; tên theo Ngôn ngữ giao diện của Chủ hộ lúc thêm; thêm được offline. [ASSUMPTION: tiêu chí trùng tên; danh sách = bộ mặc định hiện có, 13 Chi + 5 Thu]
- **Xoá Danh mục** (quyết định của chủ sản phẩm, 07/12/2026): chưa có Giao dịch → xoá ngay; có Giao dịch → chọn Danh mục cùng loại để nhận rồi xoá; báo cáo vẫn đúng. Các gạch con [ASSUMPTION]: chuyển cả Quỹ riêng người khác, Mẫu, Định kỳ, phí, Thùng rác, Giao dịch đồng bộ muộn; xoá cha xoá luôn con; Danh mục mặc định xoá được, Danh mục điều chỉnh thì không, "Phí" bị xoá thì phí mới không điền sẵn; Ngân sách của Danh mục đã xoá bị bỏ; offline được, chỉ có Hoàn tác ngay sau khi xoá; không có mục Lịch sử sửa cho Giao dịch được chuyển; Money Manager chưa rõ.
```

```
Section: FR-44 — gạch "Bộ Danh mục mặc định của Hộ mới…"
NEW (thêm câu): Danh mục phổ biến thêm về sau (FR-12) được tạo theo Ngôn ngữ giao diện của Chủ hộ lúc thêm.
```

```
Section: §13 Danh sách giả định, dòng FR-12
OLD: - FR-12 — Danh mục đã ẩn vẫn hiện ở Giao dịch cũ và trong báo cáo.
NEW: - FR-12 — … ; tiêu chí trùng tên khi thêm Danh mục phổ biến, danh sách = bộ mặc định; xoá Danh mục: chuyển cả …; xoá cha xoá luôn con; …; cách Money Manager xoá Danh mục (kiểm tra trên máy đang dùng MM).
```

Lý do: FR-12 là nơi duy nhất nói về vòng đời Danh mục; giữ kiểu ghi `[ASSUMPTION]` tại chỗ và dòng tóm tắt ở §13.

### 4.2 Kiến trúc — ARCHITECTURE-SPINE.md

```
Section: AD-7 — danh sách UUID v5
NEW (thêm):
- Danh mục phổ biến (FR-12): `(hid, category-preset:{kind}:{preset_key})`, dùng cả trong `createHousehold` lẫn trong app; ID đã là xác ghi thì thêm lại dùng UUID v7 mới; Hộ cũ có Danh mục mặc định UUID v7: nhận diện bằng tên (AD-27).
```

```
Section: AD-6 — "Rules ngoài ra chỉ kiểm tra"
OLD: … các bất biến ở AD-4, AD-12, AD-13, AD-25.
NEW: … các bất biến ở AD-4, AD-12, AD-13, AD-25, AD-27.
```

```
NEW — AD-27 Danh mục phổ biến và xoá Danh mục bằng tham chiếu chuyển (sau AD-26):
- Một nguồn `functions/src/commands/category_presets.json`; danh sách hằng Dart + test so khớp.
- Trường `preset_key`; hàm "đã có" (ID AD-7, `preset_key`, tên chuẩn hoá vi/en, kể cả đang ẩn).
- Xoá = xoá mềm qua `LedgerWriter`, một batch (Danh mục + con), `replaced_by` = Danh mục nhận hoặc null; không ghi lại gì khác, không Command.
- `effectiveCategoryId` (≤ 10 bước) áp một lần trong `LedgerStore`; giữ `storedCategoryId`; Ngân sách của Danh mục đã xoá bị bỏ.
- Vùng riêng do chính chủ vùng giải; `replaced_by = null` mà còn Giao dịch → tên cũ "(đã xoá)".
- Sửa dần khi Giao dịch/Mẫu/quy tắc định kỳ được sửa; Hoàn tác = `restore` đặt `replaced_by` null.
- Rules: `preset_key` chỉ lúc create; `replaced_by` chỉ trong delete, trỏ tới Danh mục sống cùng `kind` (`getAfter`), bất biến; restore đặt null. Rules không kiểm Giao dịch trỏ tới Danh mục sống.
- MCP (AD-26) áp cùng quy tắc giải.
```

```
Section: Đường dẫn Firestore, dòng categories
OLD: households/{hid}/categories/{id}            icon: … hoặc null
NEW: households/{hid}/categories/{id}            icon: … hoặc null; preset_key (AD-27); replaced_by khi đã xoá (AD-27); ID theo AD-7 với Danh mục phổ biến
```

Bản đồ năng lực: dòng Danh mục thêm AD-27. Frontmatter `updated: '2026-12-07'`.

Lý do: ID xác định và cách xoá đụng tới Rules, `LedgerWriter`, `LedgerStore` và mã phía máy chủ; phải là quyết định của spine để các story Epic 8–14 theo cùng một cách.

### 4.3 UX — EXPERIENCE.md

```
Section: Danh mục bề mặt, dòng S30
OLD: | S30 | Danh mục (hai cấp; tạo, sửa, ẩn, sắp xếp; chọn icon) | … | FR-12 | §Bề mặt kiểu cài đặt |
NEW: | S30 | Danh mục (hai cấp; tạo, sửa, ẩn, xoá, sắp xếp; chọn icon; thêm Danh mục phổ biến) | … | FR-12 | §Bề mặt kiểu cài đặt, HV-22 |
```

```
Section: State Patterns
NEW (hai dòng):
| Trống: Hộ chưa có Danh mục của một loại | S30, S11 | empty-state "Chưa có Danh mục Chi" + "Thêm Danh mục phổ biến" / "Tạo Danh mục" (Chủ hộ), "Chủ hộ chưa tạo Danh mục" (người khác); S11 picker trống có link tới S30 / "Nhờ Chủ hộ thêm Danh mục"; Lưu tắt "Chọn Danh mục". [ASSUMPTION] |
| Danh mục đã xoá | Sổ, S12, Lịch sử sửa, báo cáo | Có chuyển: hiện dưới Danh mục nhận. Không chuyển mà còn Giao dịch: tên cũ + " (đã xoá)". Không có trong Thùng rác. [ASSUMPTION] |
```

```
NEW — HV-22 Danh mục phổ biến và xoá Danh mục (sau HV-21), bảng các bước:
Vào "Danh mục phổ biến" (menu ⋮ S30, nút chính trạng thái trống) → sheet/hộp thoại tab Chi · Thu → hàng: icon + tên + "Thêm" / "Đã có" / "Đã có · đang ẩn" + "Hiện lại" → "Thêm N Danh mục còn thiếu" / "Đã có đủ".
Vào xoá (menu ⋮ hàng S30, "Xoá Danh mục" cuối form) → không có Giao dịch: confirm-dialog "Xoá Danh mục Thú cưng?" → có Giao dịch: màn "Xoá Danh mục Ăn uống" với số Giao dịch, Danh mục con bị xoá kèm, "Chuyển sang" (picker cùng loại; con chọn sẵn cha), tóm tắt (Mẫu, Định kỳ, Quỹ riêng, Ngân sách), "Chuyển và xoá" → snackbar + "Hoàn tác" → lỗi máy chủ: "Danh mục nhận không còn — chọn lại".
```

DESIGN.md không đổi: các màn mới ghép từ component đã có.

### 4.4 epics.md

```
Bản sao FR-12 (phần Requirements Inventory): như PRD §4.1, rút gọn.
UX-DR414 (Danh mục phổ biến), UX-DR415 (Xoá Danh mục): mới, sau UX-DR413.
Epic 3, dòng "UX-DR bổ sung": thêm "UX-DR414, UX-DR415 (Story 3.17, 3.18) · Kiến trúc bổ sung: AD-27".
FR Coverage Map, dòng FR-12: thêm "Danh mục phổ biến và xoá Danh mục (Story 3.17, 3.18, thêm 07/12/2026)".
Thứ tự phụ thuộc giữa các AD: thêm "AD-21 (LedgerStore) → AD-27; AD-26 dùng cùng quy tắc giải".
```

```
NEW — Story 3.17: Danh mục phổ biến cho mọi Hộ (11 AC Given/When/Then)
Một nguồn JSON + test so khớp Dart; ID UUID v5 + preset_key + test Rules và Command; hàm "đã có" + unit test; sheet S30 (tab Chi · Thu, trạng thái từng hàng); thêm một; "Thêm N Danh mục còn thiếu"; hai máy offline ra một Danh mục; thêm lại sau khi xoá dùng UUID v7; "Hiện lại"; Người ghi/Người xem và S11 picker trống; golden + automation test với Hộ không có Danh mục.
```

```
NEW — Story 3.18: Xoá Danh mục và chuyển Giao dịch sang Danh mục khác (14 AC Given/When/Then)
effectiveCategoryId + unit test; LedgerStore giải một lần + contract test báo cáo; điểm vào và số đếm; xoá không có Giao dịch; màn chọn Danh mục nhận; "Chuyển và xoá" một batch offline; Hoàn tác; Quỹ riêng người khác; Giao dịch đồng bộ muộn; sửa dần + Lịch sử sửa; "Phí" bị xoá; Rules + test; MCP nếu đã có; golden + automation test.
```

Văn bản đầy đủ: `epics.md` › Epic 3 › Story 3.17, Story 3.18.

## 5. Bàn giao triển khai

- **Phạm vi:** Moderate — thêm story vào backlog, sửa tài liệu; Developer agent triển khai qua pipeline.
- **Tài liệu (nhánh `docs/category-presets-delete`, worktree `om-cat`):** commit cục bộ, chưa push. Vuong push và mở PR docs-only (CI không chạy vì path filter), merge khi pipeline không ở giữa một phiên `claude -p` (merge giữa chừng làm pipeline dừng). Có thể xung đột nhỏ ở `sprint-status.yaml` nếu nhánh pipeline đã merge trước: giữ cả hai phía, chạy lại `bmad-sprint-planning`.
- **Developer (pipeline):** sau khi PR này merge, giữa hai epic của lượt chạy hiện tại, chạy `tool/automation/run_epic.sh 3 --batch`; epic 3 đã merge nên lượt này chỉ làm 3.17 rồi 3.18 (mọi story khác `done`). Nên làm 3.17 trước để Hộ của Vuong có Danh mục ngay; nếu cần gấp thì chạy `--through 3.17`.
- **Sau khi deploy `dev`:** Vuong mở S30 trên Hộ của mình → "Thêm Danh mục phổ biến" → "Thêm N Danh mục còn thiếu" cho cả Chi và Thu.
- **Tiêu chí thành công:** Hộ cũ không có Danh mục thêm được đủ 18 Danh mục trong hai chạm, không trùng kể cả khi hai máy offline; xoá Danh mục trống và Danh mục có Giao dịch hoạt động offline; báo cáo theo Danh mục sau khi xoá có tổng không đổi; Quỹ riêng người khác không bị đọc; mọi test (Flutter, Rules, Functions, automation web và Android) xanh.

## 6. Giả định cần Vuong xác nhận

1. Danh sách phổ biến = đúng bộ mặc định hiện có (18 Danh mục, phẳng, không có Danh mục con); muốn thêm Danh mục khác (ví dụ "Điện nước", "Con cái") thì sửa file JSON, Hộ mới cũng nhận.
2. Tiêu chí "đã có": cùng loại + tên chuẩn hoá (giữ dấu tiếng Việt, không phân biệt hoa thường) theo tên vi **hoặc** en, hoặc `preset_key`; Danh mục đang ẩn tính là đã có (nút "Hiện lại").
3. "Thêm tất cả" theo từng tab (Chi riêng, Thu riêng), không gộp.
4. Tên Danh mục phổ biến theo Ngôn ngữ giao diện của Chủ hộ lúc thêm.
5. Xoá Danh mục cha xoá luôn mọi Danh mục con; Giao dịch của con cũng chuyển sang Danh mục nhận (muốn giữ con thì chuyển con sang cha khác trước).
6. Danh mục con: Danh mục nhận chọn sẵn là Danh mục cha của nó.
7. Danh mục mặc định xoá được như mọi Danh mục; Danh mục hệ thống của Giao dịch điều chỉnh không xoá được; "Phí" bị xoá thì phí mới không có Danh mục điền sẵn.
8. Việc chuyển áp cả cho Thu/Chi trong Quỹ riêng của người khác (Chủ hộ không thấy, số đếm không gồm), Mẫu, Giao dịch định kỳ, Thùng rác, Giao dịch đồng bộ muộn — bằng tham chiếu `replaced_by`, không ghi lại Giao dịch.
9. Ngân sách đặt cho Danh mục đã xoá bị bỏ, không cộng vào Ngân sách của Danh mục nhận.
10. Chỉ có "Hoàn tác" ngay sau khi xoá; Danh mục đã xoá không vào Thùng rác.
11. Giao dịch được chuyển không có mục Lịch sử sửa; phiên bản cũ hiện tên Danh mục cũ "(đã xoá)".
12. Danh mục xoá khi Chủ hộ không thấy Giao dịch nào (`replaced_by = null`) mà vẫn còn Giao dịch của người khác: hiện tên cũ "(đã xoá)", vẫn tính trong báo cáo.
13. Money Manager 4.13.3 xoá Danh mục có Giao dịch thế nào: chưa rõ, kiểm tra trên máy đang dùng MM (chỉ để ghi lại khác biệt; quyết định của Vuong giữ nguyên).
