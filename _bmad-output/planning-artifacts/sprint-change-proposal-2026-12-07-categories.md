# Sprint Change Proposal — Xoá Danh mục

> **Cập nhật 07/12/2026 — Story 3.17 (Danh mục phổ biến) đã bị rút.** Vuong rút yêu cầu thêm Danh mục phổ biến cho Hộ có sẵn: "không cần thiết, hiện tại chỉ có tôi dùng, tôi đã xoá tài khoản và đăng ký lại thì vẫn ổn" (Hộ mới của Vuong đã có 18 Danh mục mặc định). Bản PR #61 của đề xuất này có Story 3.17 (danh sách JSON dùng chung, ID UUID v5 `category-preset:…`, trường `preset_key`, sheet "Danh mục phổ biến"); mọi phần đó đã được gỡ khỏi PRD, spine, EXPERIENCE.md, epics.md và `sprint-status.yaml`. Tài liệu dưới đây chỉ còn phần xoá Danh mục (Story 3.18, giữ nguyên số).

- **Ngày:** 07/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt quyết định chính (Vuong, 07/12/2026: §1); các điểm còn lại là giả định, cần Vuong xác nhận (§6). Đã áp dụng vào PRD, spine, EXPERIENCE.md, epics.md, `sprint-status.yaml`.
- **Phân loại:** Moderate (thêm 1 story vào Epic 3; sửa PRD FR-12, thêm AD-27 vào spine, thêm HV-22 vào EXPERIENCE; không đổi phạm vi MVP)

## 1. Tóm tắt vấn đề

**Nguồn:** yêu cầu của chủ sản phẩm khi dùng bản web trên `dev` (07/12/2026). Loại: yêu cầu mới từ người dùng.

**Bằng chứng (code trên `main`, 7dd6b02):**

- FR-12 chỉ cho ẩn Danh mục. Rules `categories` có `allow delete: if false` và comment "the app only hides a category"; `docs/firebase-environments.md` ghi "it never deletes one".
- Money Manager 4.13.3: tài liệu của dự án không ghi cách Money Manager xoá Danh mục có Giao dịch → **chưa rõ**, cần kiểm tra trên máy đang dùng MM. Quyết định của chủ sản phẩm thắng dù MM làm khác.

**Quyết định của chủ sản phẩm (07/12/2026):** Danh mục chưa có Giao dịch thì xoá ngay (sau xác nhận); Danh mục đã có Giao dịch thì phải chọn một Danh mục khác cùng loại để nhận các Giao dịch đó, rồi mới xoá, để báo cáo vẫn đúng.

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story kích hoạt | [x] | Không có story kích hoạt; phản hồi khi dùng bản dev |
| 1.2 Vấn đề cốt lõi | [x] | Yêu cầu mới: xoá Danh mục, có chuyển Giao dịch |
| 1.3 Bằng chứng | [x] | Xem §1 |
| 2.1 Epic hiện tại | [x] | Pipeline đang chạy Epic 8 → 14; không đổi phạm vi các epic đó |
| 2.2 Thay đổi cấp epic | [x] | Epic 3 (chủ của FR-12) thêm Story 3.18 |
| 2.3 Epic tương lai | [x] | Epic 8 (định kỳ), Epic 10 (Ngân sách), Epic 14 (MCP) đọc `category_id`: được che bởi quy tắc giải ở `LedgerStore` (AD-27), không cần sửa story của chúng; Epic 9 (nhập) chỉ ánh xạ vào Danh mục chưa xoá |
| 2.4 Epic thừa / epic mới | [N/A] | Không |
| 2.5 Thứ tự epic | [x] | Chạy `run_epic.sh 3 --batch` giữa hai epic của pipeline (xem §5) |
| 3.1 PRD | [!] | FR-12 (thêm xoá), §13 danh sách giả định |
| 3.2 Kiến trúc | [!] | AD-6 (bất biến AD-27), AD-27 mới, cây Firestore, bản đồ năng lực |
| 3.3 UX | [!] | EXPERIENCE: S30, §Bề mặt kiểu cài đặt, 2 trạng thái mới, HV-22. DESIGN.md: không cần component mới (dùng `confirm-dialog`, `picker-sheet`, `empty-state`) |
| 3.4 Tài liệu khác | [!] | `docs/firebase-environments.md` (mô hình `categories`) sửa trong Story 3.18; golden mới; Rules tests |
| 4.1 Điều chỉnh trực tiếp | [x] | Khả thi, chọn. Công sức vừa, rủi ro thấp–vừa |
| 4.2 Rollback | [N/A] | Không có gì cần hoàn tác |
| 4.3 Xem lại MVP | [N/A] | MVP không đổi |

### Epic và story

- **Epic 3** (mọi story đã xong, epic vẫn `in-progress`): thêm **Story 3.18 "Xoá Danh mục và chuyển Giao dịch sang Danh mục khác"**. Không đụng 3.1–3.16. (Số 3.17 bỏ trống vì story đó đã bị rút.)
- **Epic 8, 10, 14** (backlog, pipeline đang chạy theo thứ tự): không sửa AC. Story 3.18 đặt quy tắc giải ở `LedgerStore` nên quy tắc định kỳ, Ngân sách, đề xuất AI tự thấy Danh mục hiệu lực; AC của 3.18 nói rõ: thực thể nào đã có trong code lúc làm 3.18 thì phải được giải, MCP đã có thì sửa luôn.
- **Epic 9** (nhập file): bước ánh xạ Danh mục chỉ dùng Danh mục chưa xoá — đã đúng theo cách đọc của `LedgerStore`, không cần sửa.

### Tài liệu

- **PRD:** FR-12 thêm "xoá" vào câu mở đầu và khối "Xoá Danh mục"; §13 dòng FR-12.
- **Spine:** AD-6 thêm AD-27 vào danh sách bất biến Rules kiểm; **AD-27 mới**; cây Firestore dòng `categories`; bản đồ năng lực; `updated`.
- **EXPERIENCE.md:** S30; §Bề mặt kiểu cài đặt; §State thêm "Trống: Hộ chưa có Danh mục của một loại" và "Danh mục đã xoá"; **HV-22 Xoá Danh mục**.
- **epics.md:** bản sao FR-12; UX-DR415; dòng UX-DR/kiến trúc của Epic 3; FR Coverage FR-12; thứ tự phụ thuộc AD; Story 3.18.
- **sprint-status.yaml:** thêm `3-18-…` ở `backlog`; `epic-3` vẫn `in-progress`.

### Kỹ thuật

- `categories` thêm `replaced_by`; Rules + test Rules; `LedgerWriter` đếm 1 tra cứu cho mỗi document xoá có `replaced_by`.
- Hàm domain thuần `effectiveCategoryId`, áp một lần trong `LedgerStore`.
- Không có Command mới, không có job ghi lại hàng loạt.

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp (Direct Adjustment):** một story mới trong Epic 3, cùng các sửa tài liệu ở §4.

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

- **Công sức:** vừa (domain + `LedgerStore` + 2 màn + Rules + MCP nếu đã có).
- **Rủi ro:** thấp–vừa. (1) Pipeline đang làm Epic 8–14 trên nhánh riêng, có thể sửa cùng file (`LedgerStore`, `firestore.rules`, `sprint-status.yaml`) → chạy Epic 3 giữa hai epic, không song song. (2) Nếu Epic 14 (MCP) làm trước 3.18 thì 3.18 phải sửa luôn MCP (AC đã có).
- **Ảnh hưởng tiến độ:** thêm 1 story; không đổi mốc khác.

## 4. Đề xuất sửa chi tiết

Văn bản đầy đủ đã áp vào từng file; dưới đây là trước/sau của các chỗ chính.

### 4.1 PRD — FR-12, §13

```
Section: #### FR-12: Danh mục — câu mở đầu
OLD:
Chủ hộ có thể tạo, sửa, ẩn, sắp xếp Danh mục Thu/Chi hai cấp (cha/con). …
NEW:
Chủ hộ có thể tạo, sửa, ẩn, xoá, sắp xếp Danh mục Thu/Chi hai cấp (cha/con). …
```

```
Section: FR-12, sau gạch "Danh mục đã ẩn…"
NEW (thêm):
- **Xoá Danh mục** (quyết định của chủ sản phẩm, 07/12/2026): chưa có Giao dịch → xoá ngay; có Giao dịch → chọn Danh mục cùng loại để nhận rồi xoá; báo cáo vẫn đúng. Các gạch con [ASSUMPTION]: chuyển cả Quỹ riêng người khác, Mẫu, Định kỳ, phí, Thùng rác, Giao dịch đồng bộ muộn; xoá cha xoá luôn con; Danh mục mặc định xoá được, Danh mục điều chỉnh thì không, "Phí" bị xoá thì phí mới không điền sẵn; Ngân sách của Danh mục đã xoá bị bỏ; offline được, chỉ có Hoàn tác ngay sau khi xoá; không có mục Lịch sử sửa cho Giao dịch được chuyển; Money Manager chưa rõ.
```

```
Section: §13 Danh sách giả định, dòng FR-12
OLD: - FR-12 — Danh mục đã ẩn vẫn hiện ở Giao dịch cũ và trong báo cáo.
NEW: - FR-12 — … ; xoá Danh mục: chuyển cả …; xoá cha xoá luôn con; …; cách Money Manager xoá Danh mục (kiểm tra trên máy đang dùng MM).
```

### 4.2 Kiến trúc — ARCHITECTURE-SPINE.md

```
Section: AD-6 — "Rules ngoài ra chỉ kiểm tra"
OLD: … các bất biến ở AD-4, AD-12, AD-13, AD-25.
NEW: … các bất biến ở AD-4, AD-12, AD-13, AD-25, AD-27.
```

```
NEW — AD-27 Xoá Danh mục bằng tham chiếu chuyển (sau AD-26):
- Xoá = xoá mềm qua `LedgerWriter`, một batch (Danh mục + con), `replaced_by` = Danh mục nhận hoặc null; không ghi lại gì khác, không Command.
- `effectiveCategoryId` (≤ 10 bước) áp một lần trong `LedgerStore`; giữ `storedCategoryId`; Ngân sách của Danh mục đã xoá bị bỏ.
- Vùng riêng do chính chủ vùng giải; `replaced_by = null` mà còn Giao dịch → tên cũ "(đã xoá)".
- Sửa dần khi Giao dịch/Mẫu/quy tắc định kỳ được sửa; Hoàn tác = `restore` đặt `replaced_by` null.
- Rules: `replaced_by` chỉ trong delete, trỏ tới Danh mục sống cùng `kind` (`getAfter`), bất biến; restore đặt null. Rules không kiểm Giao dịch trỏ tới Danh mục sống.
- MCP (AD-26) áp cùng quy tắc giải.
```

```
Section: Đường dẫn Firestore, dòng categories
OLD: households/{hid}/categories/{id}            icon: … hoặc null
NEW: households/{hid}/categories/{id}            icon: … hoặc null; replaced_by khi đã xoá (AD-27)
```

Bản đồ năng lực: dòng Danh mục thêm AD-27. Frontmatter `updated: '2026-12-07'`.

Lý do: cách xoá đụng tới Rules, `LedgerWriter`, `LedgerStore` và mã phía máy chủ; phải là quyết định của spine để các story Epic 8–14 theo cùng một cách.

### 4.3 UX — EXPERIENCE.md

```
Section: Danh mục bề mặt, dòng S30
OLD: | S30 | Danh mục (hai cấp; tạo, sửa, ẩn, sắp xếp; chọn icon) | … | FR-12 | §Bề mặt kiểu cài đặt |
NEW: | S30 | Danh mục (hai cấp; tạo, sửa, ẩn, xoá, sắp xếp; chọn icon) | … | FR-12 | §Bề mặt kiểu cài đặt, HV-22 |
```

```
Section: State Patterns
NEW (hai dòng):
| Trống: Hộ chưa có Danh mục của một loại | S30, S11 | empty-state "Chưa có Danh mục Chi" + "Tạo Danh mục" (Chủ hộ), "Chủ hộ chưa tạo Danh mục" (người khác); S11 picker trống có link tới S30 / "Nhờ Chủ hộ tạo Danh mục"; Lưu tắt "Chọn Danh mục". [ASSUMPTION] |
| Danh mục đã xoá | Sổ, S12, Lịch sử sửa, báo cáo | Có chuyển: hiện dưới Danh mục nhận. Không chuyển mà còn Giao dịch: tên cũ + " (đã xoá)". Không có trong Thùng rác. [ASSUMPTION] |
```

```
NEW — HV-22 Xoá Danh mục (sau HV-21), bảng các bước:
Vào xoá (menu ⋮ hàng S30, "Xoá Danh mục" cuối form) → không có Giao dịch: confirm-dialog "Xoá Danh mục Thú cưng?" → có Giao dịch: màn "Xoá Danh mục Ăn uống" với số Giao dịch, Danh mục con bị xoá kèm, "Chuyển sang" (picker cùng loại; con chọn sẵn cha), tóm tắt (Mẫu, Định kỳ, Quỹ riêng, Ngân sách), "Chuyển và xoá" → snackbar + "Hoàn tác" → lỗi máy chủ: "Danh mục nhận không còn — chọn lại".
```

DESIGN.md không đổi: các màn mới ghép từ component đã có.

### 4.4 epics.md

```
Bản sao FR-12 (phần Requirements Inventory): như PRD §4.1, rút gọn.
UX-DR415 (Xoá Danh mục): mới, sau UX-DR413 (UX-DR414 bỏ trống, thuộc story đã rút).
Epic 3, dòng "UX-DR bổ sung": thêm "UX-DR415 (Story 3.18) · Kiến trúc bổ sung: AD-27".
FR Coverage Map, dòng FR-12: thêm "xoá Danh mục (Story 3.18, thêm 07/12/2026)".
Thứ tự phụ thuộc giữa các AD: thêm "AD-21 (LedgerStore) → AD-27; AD-26 dùng cùng quy tắc giải".
```

```
NEW — Story 3.18: Xoá Danh mục và chuyển Giao dịch sang Danh mục khác (14 AC Given/When/Then)
effectiveCategoryId + unit test; LedgerStore giải một lần + contract test báo cáo; điểm vào và số đếm; xoá không có Giao dịch; màn chọn Danh mục nhận; "Chuyển và xoá" một batch offline; Hoàn tác; Quỹ riêng người khác; Giao dịch đồng bộ muộn; sửa dần + Lịch sử sửa; "Phí" bị xoá; Rules + test; MCP nếu đã có; golden + automation test.
```

Văn bản đầy đủ: `epics.md` › Epic 3 › Story 3.18.

## 5. Bàn giao triển khai

- **Phạm vi:** Moderate — thêm story vào backlog, sửa tài liệu; Developer agent triển khai qua pipeline.
- **Tài liệu:** đã merge vào `main` (PR #61); việc rút Story 3.17 đi bằng một PR docs-only sau.
- **Developer (pipeline):** giữa hai epic của lượt chạy hiện tại, chạy `tool/automation/run_epic.sh 3 --batch`; epic 3 đã merge nên lượt này chỉ làm 3.18 (mọi story khác `done`).
- **Tiêu chí thành công:** xoá Danh mục trống và Danh mục có Giao dịch hoạt động offline; báo cáo theo Danh mục sau khi xoá có tổng không đổi; Quỹ riêng người khác không bị đọc; Hoàn tác trả mọi thứ về như cũ; mọi test (Flutter, Rules, Functions, automation web và Android) xanh.

## 6. Giả định cần Vuong xác nhận

1. Xoá Danh mục cha xoá luôn mọi Danh mục con; Giao dịch của con cũng chuyển sang Danh mục nhận (muốn giữ con thì chuyển con sang cha khác trước).
2. Danh mục con: Danh mục nhận chọn sẵn là Danh mục cha của nó.
3. Danh mục mặc định xoá được như mọi Danh mục; Danh mục hệ thống của Giao dịch điều chỉnh không xoá được; "Phí" bị xoá thì phí mới không có Danh mục điền sẵn.
4. Việc chuyển áp cả cho Thu/Chi trong Quỹ riêng của người khác (Chủ hộ không thấy, số đếm không gồm), Mẫu, Giao dịch định kỳ, Thùng rác, Giao dịch đồng bộ muộn — bằng tham chiếu `replaced_by`, không ghi lại Giao dịch.
5. Ngân sách đặt cho Danh mục đã xoá bị bỏ, không cộng vào Ngân sách của Danh mục nhận.
6. Chỉ có "Hoàn tác" ngay sau khi xoá; Danh mục đã xoá không vào Thùng rác.
7. Giao dịch được chuyển không có mục Lịch sử sửa; phiên bản cũ hiện tên Danh mục cũ "(đã xoá)".
8. Danh mục xoá khi Chủ hộ không thấy Giao dịch nào (`replaced_by = null`) mà vẫn còn Giao dịch của người khác: hiện tên cũ "(đã xoá)", vẫn tính trong báo cáo.
9. Money Manager 4.13.3 xoá Danh mục có Giao dịch thế nào: chưa rõ, kiểm tra trên máy đang dùng MM (chỉ để ghi lại khác biệt; quyết định của Vuong giữ nguyên).
