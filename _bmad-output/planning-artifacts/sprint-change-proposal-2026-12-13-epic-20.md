# Sprint Change Proposal — Hoàn thiện sau Đám tiệc và Vàng (Epic 20)

- **Ngày:** 13/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch (bmad-correct-course). Chỉ các quyết định Vuong đã nêu ngày 12–13/12/2026 (§2) được coi là đã duyệt; mọi điều còn lại mang `[ASSUMPTION]` và nằm ở §5.
- **Trạng thái:** hướng đi đã duyệt; các giả định ở §5 chờ Vuong xác nhận (không chặn pipeline).
- **Phân loại:** Minor–Moderate — thêm Epic 20 (4 story) vào backlog; không đổi PRD, spine, DESIGN.md, dữ liệu, Rules hay Functions.

## 1. Vấn đề

**Nguồn:** Vuong dùng app trên `dev` và kiểm kết nối claude.ai ngày 12/12/2026. Loại: yêu cầu hoàn thiện từ chủ sản phẩm, một lỗi cấu hình đã kiểm chứng, và yêu cầu hiệu năng.

1. **Thiếu Danh mục khi đang ghi.** Bảng chọn Danh mục ở S11 chỉ có "Mở Danh mục" khi loại đó trống. Muốn thêm hay sửa một Danh mục giữa chừng thì phải bỏ form. Money Manager Android 4.13.3 có biểu tượng bút chì trên bảng chọn Danh mục mở cài đặt Danh mục.
2. **claude.ai không kết nối được.** S41 và `docs/mcp.md` đưa URL `https://asia-southeast1-<project>.cloudfunctions.net/mcp` (một `[ASSUMPTION]` từ Story 14.2). Kiểm trên `dev` ngày 12/12/2026: qua URL này metadata OAuth (issuer, `authorization_endpoint`) mất đường dẫn `/mcp`, nên `/authorize` trả 404. OAuth chỉ chạy ở host riêng của function `https://mcp-<số dự án>.asia-southeast1.run.app` (`dev` 1082539481188, `prod` 1029321711137, bằng `messagingSenderId` trong `firebase_options_<flavor>.dart`). Token cá nhân (`om_pat_…`, Claude Code/Desktop) chạy ở cả hai URL.
3. **Hiệu năng.** Vuong: app phải nhanh và mượt. Bản rà soát mã (12/12/2026) thấy: mỗi dòng Giao dịch watch 8–10 provider (cả ảnh chụp sổ) và tự dựng `BookLabels`, đo chữ bằng `TextPainter` mỗi lần dựng; formatter số và ngày tạo mới mỗi lần gọi; Home, S24, S26 tính `accountLayout`, tổng Kỳ, xu hướng tài sản ròng, số liệu theo Ngày/Tháng/Năm trong `build`; S30, bộ chọn icon (khoảng 160 ô), bảng chọn Danh mục, Báo cáo, Định kỳ, Mẫu, Ngân sách dựng mọi hàng ngay; bảng Sổ S14 có `IntrinsicHeight` lồng nhau và tra key O(n); nhiều `IntrinsicHeight`, `Opacity`, `CustomPaint` không `RepaintBoundary`. Chi tiết theo file ở Story 20.3, 20.4.

## 2. Quyết định của Vuong (12–13/12/2026)

1. **Nút "Sửa Danh mục"** (bút chì, `Symbols.edit_rounded`) trên hàng tiêu đề bảng chọn Danh mục, cạnh "Đóng", ở S11 và ở form Mẫu, form Định kỳ; không ở Bộ lọc Sổ. Chỉ Chủ hộ (người quản lý được Danh mục, như `canManage` của S30). Chạm → S30 (`/household/categories`) mở trên form, đúng đoạn Chi/Thu của form; form giữ mọi trạng thái; quay lại → form, bảng chọn mở lại với danh sách mới. Chạy trên web (rộng) và Android. Theo Money Manager 4.13.3.
2. **URL máy chủ MCP trong app** là dạng `https://mcp-<số dự án>.asia-southeast1.run.app` suy từ số dự án; cập nhật `docs/mcp.md` (mục URL, ví dụ Claude Code/Desktop, các bước thêm connector trên claude.ai web: Customize → Connectors → Add custom connector; tài khoản tổ chức Team/Enterprise có thể bị quản trị viên tắt custom connector — dùng tài khoản cá nhân; app điện thoại dùng connector đã thêm trên web); bỏ chú thích `[ASSUMPTION]` cũ.
3. **Hiệu năng:** tối ưu danh sách và việc dựng lại màn theo `docs/riverpod-guide.md`; chia hai story: 20.3 (nền chung, dòng Giao dịch, provider dẫn xuất cho Home, Tài khoản, chi tiết Tài khoản tiền), 20.4 (danh sách lười ở Danh mục, bộ chọn icon, bảng chọn, Báo cáo, Định kỳ, Mẫu, Ngân sách, bảng Sổ S14, việc nhỏ).
4. **Giữ nguyên hiệu ứng mờ (`BackdropFilter`) của thanh trên và thanh dưới** — ràng buộc, không phải chỗ để tối ưu. Không thiết kế lại.
5. Epic chạy không người trông bằng `run_epic.sh 20 --batch`, sau Story 9.5; không story nào cần việc "Ask Vuong".

## 3. Ảnh hưởng

| Mục | Ảnh hưởng |
|---|---|
| PRD | Không đổi. FR-12 và FR-58 vẫn đúng; 20.3, 20.4 phục vụ NFR-5. |
| Architecture spine | Không đổi. AD-26 đã ghi origin `*.run.app`; chỉ code app đã giả định sai URL. |
| EXPERIENCE.md | S11 › Danh mục (nút Sửa và luồng quay lại), bảng bề mặt S30, S41; §Kết nối AI (URL `run.app`, nhóm claude.ai); §Responsive & Platform thêm đoạn **Hiệu năng** (dựng lười, không đổi giao diện, giữ nền mờ). |
| DESIGN.md | Không đổi (tránh đổi frontmatter làm đỏ test token). Nút Sửa dùng `picker-sheet` và icon button có sẵn; nhóm claude.ai dùng `grouped-list`, `button-tonal`. |
| epics.md | Thêm UX-DR503–UX-DR507, Epic 20 trong Epic List, 4 story đủ AC; ghi chú độ phủ FR-12, FR-58; thêm một dòng ở bảng đối chiếu Money Manager. |
| sprint-status.yaml | Thêm `epic-20`, 4 story `backlog`, `epic-20-retrospective: optional`; không đổi trạng thái nào khác. |
| Code (khi làm) | `lib/presentation/record/`, `categories/`, `templates/`, `recurring/`, `settings/`, `book/`, `home/`, `accounts/`, `reports/`, `budgets/`, `trash/`, `common/`, `theme/focus_ring.dart`, `app/router.dart` (tham số `kind` của S30), `lib/domain/integrations/ai_connections.dart`, `lib/domain/money/money_format.dart`, `lib/domain/period/day_format.dart`, `docs/mcp.md`; ARB `vi`/`en` thêm chuỗi. Không đổi Firestore, Rules, Functions, `LedgerStore`, `LedgerWriter`. |
| Test | Story 20.1, 20.2 thêm golden có chủ đích (nút Sửa, nhóm claude.ai). Story 20.3, 20.4 **không** chụp lại golden cũ; thêm unit test provider (đếm listener) và widget test đếm lần dựng, dựng lười. |
| Thứ tự và xung đột | 20.1 → 20.2 → 20.3 → 20.4. 20.1 và 20.4 cùng sửa `record_pickers.dart` và S30: 20.1 trước, 20.4 giữ nút và luồng của 20.1. 20.4 dùng provider `accountLayout`, `accountBalances` và bộ đệm formatter của 20.3. |

**Hướng đi:** Direct Adjustment — thêm một epic nhỏ sau các epic đang có; không rollback, không đổi MVP. Công sức: 20.1, 20.2 nhỏ; 20.3, 20.4 trung bình. Rủi ro chính: tối ưu làm lệch golden hay hành vi (chặn bằng luật "golden cũ không đổi, test hành vi giữ xanh"), và test cũ tìm hàng ngoài màn hình khi danh sách thành lười (chỉ đổi sang `scrollUntilVisible`).

## 4. Việc kiểm tay (không bắt buộc, không chặn pipeline)

- Sau CD `dev` của Story 20.2: Vuong thêm connector trên claude.ai bằng URL `dev` hiện ở S41, Cho phép ở S43, hỏi đọc sổ.
- Sau Story 20.4: Vuong hoặc Claude đo bản `--profile` trên máy ảo Android (DevTools › Performance) ở Sổ › Ngày, Home, Danh mục, Báo cáo, so với trước 20.3; ghi vào retrospective.

## 5. Giả định cần Vuong xác nhận

1. `[ASSUMPTION]` (20.1, Claude đề xuất) Nếu trong lúc ở S30 có **đúng một** Danh mục mới của loại đó được tạo, form chọn sẵn nó khi quay lại (bảng chọn mở lại với dấu chọn ở nó); không có hoặc từ hai Danh mục mới trở lên thì không tự chọn.
2. `[ASSUMPTION]` (20.1) Nút Sửa chỉ ở S11 (cả ô "Danh mục phí"), form Mẫu, form Định kỳ; **không** ở các bảng chọn Danh mục khác: sửa hàng loạt ở Sổ, Ngân sách, S50 Form Đám tiệc, sửa đề xuất AI.
3. `[ASSUMPTION]` (20.1) Trên màn rộng, app chưa có S30 dạng hộp thoại; S30 mở bằng đường đẩy route sẵn có của "Mở Danh mục", hiện trên `record-form-panel` (hộp thoại form vẫn còn bên dưới), thay vì vẽ S30 mới trong hộp thoại.
4. `[ASSUMPTION]` (20.1) Danh mục phí mở S30 ở đoạn Chi; nếu Danh mục đang chọn của form bị ẩn hay xoá trong lúc ở S30 thì form xử lý như khi việc đó đến từ máy khác (hành vi hiện có).
5. `[ASSUMPTION]` (20.2, Claude đề xuất) S41 thêm nhóm "Kết nối từ claude.ai" (sau danh sách kết nối, chỉ khi Hộ đã bật kết nối AI, mọi Vai trò thấy): hàng địa chỉ + nút "Sao chép" + ghi chú các bước; vị trí và câu chữ do Claude đề xuất.
6. `[ASSUMPTION]` (20.3, 20.4, Claude đề xuất) Golden cũ không được chụp lại: thay đổi nào làm lệch golden thì bỏ, không nhận "lệch nhưng trông như nhau" vì pipeline không người không tự đánh giá được.
7. `[ASSUMPTION]` (20.3, 20.4) Không thêm package mới.
8. `[ASSUMPTION]` (20.4) Ô tìm của bộ chọn icon lọc sau khi ngừng gõ 200 ms.
9. `[ASSUMPTION]` (20.4) Bảng Sổ S14: ưu tiên một thanh cuộn ngang chung nếu giữ được cột chọn và cột số tiền ghim mà không thêm package; nếu không thì giữ `LinkedScrollGroup`.
10. `[ASSUMPTION]` (20.4) Ở chế độ Sắp xếp của S30, danh sách Danh mục con của một cha (thường ít) được để không lười.
11. `[ASSUMPTION]` (20.3, 20.4) Ngưỡng trong test đếm lần dựng (ví dụ sửa một Giao dịch không dựng lại hàng của ngày khác; danh sách 200 mục dựng ít hơn hẳn 200 ở 390 × 844) do Claude đặt.
12. `[ASSUMPTION]` Thứ tự story 20.1 → 20.2 → 20.3 → 20.4.

## 6. Bàn giao

- **Tài liệu đã đổi:** `epics.md` (UX-DR503–UX-DR507, Epic List, Epic 20, độ phủ FR, đối chiếu Money Manager), `EXPERIENCE.md`, `sprint-status.yaml`, tài liệu này.
- **Làm:** `tool/automation/run_epic.sh 20 --batch` sau Story 9.5.
- **Xem lại:** Vuong trả lời các giả định ở §5 khi tiện; đổi giả định nào thì sửa `epics.md` rồi chạy lại `bmad-sprint-planning`.
