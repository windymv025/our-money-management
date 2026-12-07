# Sprint Change Proposal — Ô nhập viền làm nhẹ

- **Ngày:** 07/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt (Vuong, 07/12/2026, chọn "viền làm nhẹ" trong ba phương án); đã áp dụng vào DESIGN.md, epics.md
- **Phân loại:** Minor (thêm Story 4.10 vào Epic 4; chỉ đổi giao diện, không đổi FR, AD hay dữ liệu)

## 1. Tóm tắt vấn đề

**Nguồn:** phản hồi của chủ sản phẩm khi dùng bản dev ("mấy cái TextField này không được đẹp"). Loại: yêu cầu giao diện từ người dùng, không phải lỗi.

**Bằng chứng** (`lib/presentation/theme/app_theme.dart` `_inputDecorationTheme`, golden `account_form_compact.png`, `record_form_transfer.png`):

- Mọi ô có viền 1px `outline` (#6E7977) đậm, nên form nhiều ô trông như một chồng hộp.
- Nền `surface-container-lowest` (trắng) gần trùng nền màn, vừa có nền vừa có viền mà không thêm thông tin.
- Nhãn `label-md` luôn khoét vào viền (`FloatingLabelBehavior.always`), kể cả khi ô trống: ô trống chỉ còn chữ nhỏ trên viền.
- Ô chọn mở sheet trông giống ô gõ chữ.

## 2. Phương án đã cân nhắc

| Phương án | Mô tả | Phạm vi code | Kết luận |
|---|---|---|---|
| Viền làm nhẹ | Giữ kiểu Outlined của Material 3, viền nhạt hơn, bỏ nền, bo 12, nhãn nằm trong ô khi trống | Theme + `AmountInput` + vài `InputDecoration` riêng, khoảng 2–3 file | **Chọn** |
| B — nền nhạt, nhãn ở trên | Nhãn ngoài ô, ô nền xám không viền | Widget bọc mới, sửa khoảng 42 chỗ trong 13 file | Không chọn: tốn công hơn nhiều |
| Gạch chân (Material Standard) | Không viền, chỉ gạch chân | Theme | Không chọn: ô chọn khó nhận ra là bấm được |
| Tuỳ chọn trong Cài đặt | Người dùng tự đổi kiểu ô | Golden và thiết kế nhân đôi lâu dài | Không chọn: ít giá trị, chi phí kéo dài |

Material Components Android ghi Outlined là kiểu mặc định, và nói mức nổi bật thấp của nó giúp form nhiều ô gọn hơn; vì vậy giữ Outlined và chỉ chỉnh độ đậm.

## 3. Ràng buộc tương phản

`outline-variant` (#BDC9C6) chỉ đạt 1,7:1 với nền thẻ, dưới mức 3:1 mà WCAG 1.4.11 đòi cho ranh giới ô nhập, và DESIGN đã cấm dùng nó làm ranh giới. Thêm token mới:

| Token | Giá trị | Tương phản |
|---|---|---|
| `outline-field` | #879290 | 3,21:1 trên thẻ trắng, 3,05:1 trên nền màn |
| `outline-field-dark` | #5E7A76 | 3,29:1 trên thẻ tối, 3,74:1 trên nền màn tối |

`outline` (#6E7977, 4,5:1) giữ nguyên cho toggle, chip nhập và các chi tiết khác.

## 4. Thay đổi đã áp dụng

**DESIGN.md**
- §colors: thêm `outline-field`, `outline-field-dark`.
- `text-field`: nền `transparent`, viền `outline-field`, bo `rounded.md`, `labelBehavior: auto` (nhãn `body-lg` trong ô khi trống, `label-md` trên viền khi có tiêu điểm hoặc giá trị), nhãn `primary` khi có tiêu điểm, gợi ý chỉ khi có tiêu điểm và còn trống, ô chọn dùng `chevron_right`.
- `date-time-field`: nền `transparent`, viền `outline-field`, bo `rounded.md`.
- `amount-input`: viền `outline-field` (giữ nền và bo góc).
- §Colors, §Shapes, §Components: cập nhật văn bản theo các điểm trên. Bỏ câu "Nhãn luôn hiện phía trên giá trị": nhãn vẫn luôn hiện, nhưng nằm trong ô khi ô trống.

**epics.md**
- UX-DR3, UX-DR11, UX-DR32 sửa theo DESIGN; thêm UX-DR416.
- Epic 4: thêm UX-DR32, UX-DR416 vào dòng UX-DR bổ sung; thêm **Story 4.10: Ô nhập viền làm nhẹ**.

**sprint-status.yaml:** thêm `4-10-ô-nhập-viền-làm-nhẹ: backlog` (chạy lại `bmad-sprint-planning`).

Không đổi PRD, spine, EXPERIENCE.md (EXPERIENCE chỉ dẫn tới `text-field`).

## 5. Bàn giao

- **Người làm:** `bmad-build` hoặc `run_epic.sh 4` (chỉ còn Story 4.10 trong Epic 4).
- **Thành công khi:** mọi ô nhập trên Android và web theo UX-DR32 mới ở cả sáng lẫn tối; golden cập nhật; widget test và test tự động vẫn qua; không màn nào tự đặt màu viền ô nhập.
- **Rủi ro:** thấp. Nhãn nằm trong ô làm chiều cao ô không đổi (minHeight 56 giữ nguyên). Cần xem lại các ô có `prefix`/`suffix` (đơn vị tiền ₫) để nhãn khi nằm trong ô không đè lên chúng.
