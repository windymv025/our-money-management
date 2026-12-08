# Sprint Change Proposal — Bố cục gọn từ rà soát UX (Story 4.13–4.19)

- **Ngày:** 08/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** rà soát UX và năm câu hỏi của nó đã được Vuong trả lời (08/12/2026, mục 2); đã áp dụng vào DESIGN.md, EXPERIENCE.md, epics.md và sprint-status.yaml. Các điểm `[ASSUMPTION]` ở mục 7 chờ Vuong xác nhận, không chặn việc bắt đầu Story 4.13.
- **Phân loại:** Moderate (thêm bảy story vào Epic 4, trước Epic 11; đổi điều hướng chính; không đổi FR, AD, dữ liệu hay Rules)
- **Nguồn:** [ux-reviews/ux-review-2026-12-08.md](ux-reviews/ux-review-2026-12-08.md) (đề xuất P1–P15, gom story ở §3.4, câu hỏi ở §4)
- **Liên quan:** [sprint-change-proposal-2026-12-08-record-buttons.md](sprint-change-proposal-2026-12-08-record-buttons.md) (Story 4.11), [sprint-change-proposal-2026-12-08-day-heading.md](sprint-change-proposal-2026-12-08-day-heading.md) (Story 4.12). Proposal này giữ mọi hành vi của hai story đó.

## 1. Tóm tắt vấn đề

**Mục tiêu của Vuong:** app phải tinh gọn, chừa chỗ cho những việc người dùng hay làm và hay xem.

**Rà soát UX (Sally, 08/12/2026)** trên app đã dựng (epic 1–9, một phần 10), ở 360 × 800 và 1280 × 800: mỗi màn chính đặt 3–5 lớp "khung" (bộ chuyển, bộ chọn khoảng, ô tìm, chip lọc, thẻ Kỳ to có hai dòng chú thích) trước thứ người dùng mở màn để xem. Ví dụ: Sổ › Ngày chỉ thấy khoảng 3 Giao dịch trên màn đầu; Báo cáo phải cuộn mới thấy biểu đồ; S24 dành nửa màn cho biểu đồ tài sản ròng và ba nút lớn; tab thứ năm "Hộ" là một hub ít dùng trong khi Money Manager đặt "Tài khoản" ở đó. Chi tiết và số đo ở rà soát, Phụ lục A, B.

**Loại:** yêu cầu từ chủ sản phẩm về cách bày, phần lớn là tính năng chung với Money Manager (danh sách Daily, Stats, Accounts, Settings), nên quy tắc Money Manager áp dụng khi PRD không nói khác (AGENTS.md).

## 2. Quyết định (Vuong đã duyệt, 08/12/2026)

1. **Tab thứ năm (P13): có.** Thanh dưới thành **Trang chủ · Sổ · [+] · Báo cáo · Tài khoản**. Tab Tài khoản là S24 với đoạn Tài khoản tiền · Quỹ. Thành viên, Cài đặt Hộ, Danh mục, Mẫu, Định kỳ, Thùng rác, Cài đặt vào hub **Hộ và Cài đặt** sau một nút trên thanh trên. **Chọn nút ⚙ (bánh răng), không dùng ảnh đại diện**: hub chủ yếu là việc của Hộ chứ không phải của riêng người dùng; Money Manager dùng bánh răng; chip Vai trò đã nằm ở thanh trên nên ảnh đại diện thêm một thứ trông giống. Desktop: sidebar có mục "Hộ và Cài đặt" tương ứng. Bỏ qua Epic 15.
2. **Chạm hàng Giao dịch vẫn mở S12 (P6).** Sửa · Sao chép · Xoá lên thanh trên của S12; bỏ dòng "Người sửa cuối". Hành vi của Money Manager (chạm hàng có mở thẳng form sửa không) vẫn cần kiểm trên điện thoại (mục 8).
3. **Chú thích phạm vi một dòng + ⓘ ở mọi nơi (P2):** Home, Sổ, Báo cáo, Ngân sách. Nhãn đọc của dòng vẫn là câu đầy đủ.
4. **Tự mở bảng Danh mục sau khi gõ số tiền (P10) cho mọi người, không có cài đặt;** không bao giờ khi trình đọc màn hình bật (nhận biết bằng `MediaQuery.accessibleNavigation`), chỉ khi Danh mục còn trống.
5. **Mọi story mới làm trước Epic 11, ngay sau Story 4.12.**

**Quyết định của proposal này (không cần Vuong, nêu để rõ):**

- Tách bốn story của rà soát (§3.4) thành bảy, mỗi story một nhóm màn để không có hai story sửa cùng file và golden: xem mục 6.
- Số tiền trong `summary-strip` dùng `currency-body` (không phải `title-md` như rà soát viết), vì `title-md` không có trong DESIGN.md và không thêm token chữ.
- Rà soát (P4) đề xuất bỏ heading "Kỳ này" ở Home. Proposal giữ nó làm **dòng đầu của Period card** ("Kỳ này · 05/11 – 04/12/2026 · Ngày 24/30"): không tốn thêm dòng mà trình đọc màn hình vẫn nhảy theo heading được (UX-DR311). Heading "Ghi nhanh" giữ đúng như Story 4.11.
- Spine kiến trúc và PRD không đổi (mục 3).

## 3. Phân tích ảnh hưởng (checklist)

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story gây ra | [x] | Không phải story lỗi; rà soát toàn app sau epic 1–9 |
| 1.2 Loại vấn đề | [x] | Yêu cầu mới từ chủ sản phẩm (mật độ, điều hướng), theo Money Manager |
| 1.3 Bằng chứng | [x] | Rà soát Phụ lục A (code, golden), Phụ lục B (ước tính sau đề xuất) |
| 2.1 Epic hiện tại | [x] | Epic 4 nhận Story 4.13–4.19 sau 4.12. Pipeline đang chạy Epic 10 trên nhánh khác; không đụng |
| 2.2 Epic 10 | [!] | Story 10.1, 10.2 (đã dựng trên `auto/epic-10`): nút "Sửa Ngân sách" lớn thành nút chữ "Sửa" ở Story 4.16. E2E Epic 10 (key `budget-limit`) giữ |
| 2.3 Epic 11 | [x] | 11.2: ô chọn trên hàng gọn trong khối ngày, "Chọn tất cả kết quả" cạnh "N Giao dịch khớp". 11.3: `day-note-card` trong khối ngày. 11.5: thứ tự Tab theo đầu Book mới, sidebar năm mục. Đã sửa AC |
| 2.4 Epic 12 | [x] | AD-28 (`/transaction/new/<kind>`), widget, thông báo, lối tắt không đổi. Cài đặt mở từ ⚙; ghi chú ở đầu Epic 12 |
| 2.5 Epic 13 | [x] | Mục Cài đặt mới dùng `settings-row`; màu Thu/Chi áp cho `summary-strip`. Ghi chú ở đầu Epic 13 |
| 2.6 Epic 14 | [x] | Banner "Đề xuất từ AI" đặt sau Period card ở Home (Story 4.15); S41 dưới ⚙ › Cài đặt. Không sửa AC |
| 2.7 Epic 15 | [N/A] | Bỏ qua theo yêu cầu |
| 3.1 PRD | [N/A] | Không FR nào đổi chữ: FR-7, FR-24, FR-25 mô tả nội dung, không bố cục; FR-13/FR-24/FR-50 vẫn có chú thích phạm vi luôn hiện (một dòng + ⓘ, nhãn đọc đầy đủ) |
| 3.2 Spine kiến trúc | [N/A] | AD-28 chỉ liệt kê lối vào từ ngoài app; tab và hub là route trong app. Không đổi AD |
| 3.3 UX | [!] → [x] | DESIGN.md, EXPERIENCE.md đã sửa (mục 5) |
| 3.4 Mockup | [!] | `key-home-mobile`, `key-book-mobile`, `key-money-accounts-mobile`, mockup S11 còn bố cục cũ; spine thắng mockup. Vẽ lại là tuỳ chọn, không chặn story |
| 3.5 Test và golden | [!] | Gần như mọi golden compact và expanded chụp lại (liệt kê trong từng story); `integration_test/app_test.dart` đổi đường tới hub (helper `openHub`) |
| 4 Hướng đi | [x] | Điều chỉnh trực tiếp: thêm bảy story; không rollback, không đổi phạm vi MVP |

**Ảnh hưởng kỹ thuật chính:**

- `lib/presentation/book/`: `transaction_row.dart`, `day_group_header.dart` (trong khối), `book_screen.dart` (khối ngày, `book-toolbar` ghim, sheet Bộ lọc), `book_summary*.dart` (thành `summary-strip`), `book_period_selector.dart` (bỏ chú thích), `book_table*.dart` (dải trên bảng, header dính).
- `lib/presentation/home/home_body.dart` (thứ tự, Số dư thu gọn, hai cột), `period_card`/summary card.
- `lib/presentation/reports/` (thứ tự S16, ô chọn loại, menu ⋮), `budgets/` (nút "Sửa").
- `lib/presentation/transactions/transaction_detail_screen.dart` (thanh trên), `record/record_form_screen.dart` (thứ tự trường, tự mở, nút "Xong"), picker Danh mục.
- `lib/presentation/accounts/` (S24, S26/S27, S29), `household/members_screen.dart`, `settings/` (`settings-row`).
- `lib/app/router.dart`, `app_shell.dart`, `AppDestination` (tab Tài khoản, hub ngoài shell, chuyển tiếp đường cũ); `domain/accounts/collapsed_groups_repository.dart` (phạm vi `home`).
- ARB `vi`, `en`: câu phạm vi ngắn, "Con số này gồm gì", "Giải thích con số", "Bộ lọc", "Tìm Giao dịch", "Đóng tìm", "N Giao dịch khớp", "Tài khoản"/"Accounts", "Hộ và Cài đặt", "Tuỳ chọn báo cáo", "Xong", nhãn đọc mới.
- Không đổi `domain/` tính toán, `LedgerWriter`, Firestore, Rules, Functions.

## 4. Hướng đi đề xuất

**Điều chỉnh trực tiếp.** Bảy story, mỗi story M (2–3 ngày một phiên `bmad-build-auto`), 4.19 cỡ L vì đụng router và toàn bộ integration test. Làm trước Epic 11 vì 11.2, 11.3, 11.5 dựng trên hàng Giao dịch, tiêu đề ngày và đầu Book; làm sau thì phải sửa lại golden và test của Epic 11. 4.19 đặt cuối Epic 4 (vẫn trước Epic 12) để các story trước không chụp golden thanh dưới hai lần, và trước Epic 12 vì lối tắt Android trỏ tới route.

**Rủi ro:**

- Nhiều golden và test đổi cùng lúc: mỗi story liệt kê golden của nó; golden Linux chụp ở bước QA của epic như mọi story Epic 4.
- Đổi tab thứ năm làm người đã quen tab Hộ tìm Cài đặt lâu hơn lần đầu. Gia đình đang quen Money Manager (có tab Accounts, bánh răng cho cài đặt), nên rủi ro thấp.
- Tự mở bảng Danh mục có thể gây khó chịu cho người muốn nhập Tài khoản tiền trước: chỉ mở một lần, chạm trường khác trước thì không mở, đóng không mở lại.
- Trên web không biết trình đọc màn hình có bật: bảng tự mở vẫn là hộp thoại giữ tiêu điểm, có tiêu đề và nút Đóng (giới hạn đã biết).

## 5. Thay đổi đã áp dụng (cũ → mới)

### DESIGN.md

**Frontmatter** (không thêm token màu, chữ, khoảng cách, bo góc hay bóng; `design_tokens_test.dart` vẫn 42 + 42 màu, 13 typography, 13 spacing, 6 rounded, 7 + 7 elevation):

- `transaction-row` — cũ: nền `surface-container-lowest`, radius `md`, padding `space-md`, bóng `level-1-row`, minHeight 64, ba dòng, icon 40, số tiền `title-sm`/`label-lg`. Mới: nền trong suốt, radius 0, padding `space-sm-md space-md`, bóng `level-0`, minHeight 56, `tiers: 2`, icon 36, `noteMaxLines: 1`, số tiền `currency-body` 600.
- Thêm `day-group` (nền `surface-container-lowest`, `rounded.md`, bóng `level-1-row`, đường `outline-variant` thụt 64, cách khối `space-sm`).
- Thêm `summary-strip`, `scope-note`, `book-toolbar` (ngưỡng ghim 40% `[ASSUMPTION]`, ô tìm 320 ở expanded, huy hiệu `primary`/`on-primary` `label-sm`), `settings-row`, `page-layout` (1200 / 680 / 7fr 5fr / từ 960 `[ASSUMPTION]`).
- `summary-card`: biến thể Home (`homeTileIcon: none`, `homeEyebrowIsHeading`). `period-selector`: chú thích chỉ trong sheet. `picker-sheet`: `categoryInitialHeight` 60%, `searchThreshold` 12. `account-group-header`: `homeDefault: collapsed`. `top-app-bar`: khoá hành động + `hubButtonIcon: settings`. `net-worth-chart`: `collapsedByDefault`, hàng tóm tắt, `minPeriodsForChart: 3`. `book-table`: `headerSticky`, dải tổng ở trên.

**Văn bản:** Typography (số tiền hàng `currency-body`, heading phần Home `label-lg`, `label-sm` thêm huy hiệu Bộ lọc), Layout (expanded 1200/680/hai cột), Elevation (`day-group`), Components (`top-app-bar`, `bottom-nav` năm ô mới, `sidebar-nav`, `transaction-row`, `day-group`, `book-table` + `book-toolbar`, picker, `summary-card` Home, `period-selector`, `segmented-tabs`, `net-worth-chart`, `account-group-header`, đoạn mới `summary-strip`, `scope-note`, `settings-row`, `page-layout`), Do's and Don'ts thêm ba hàng (danh sách gom khối theo ngày + dải tổng một hàng + phạm vi một dòng có câu đầy đủ trong nhãn đọc; nút quản lý trên thanh trên, không chiếm đầu màn; chỉ dùng token sẵn có, không thêm `title-md`/`title-sm` hay màu mới).

### EXPERIENCE.md

- §Inspiration › Money Manager: thêm mật độ và điều hướng theo Money Manager.
- §IA › Khung điều hướng: thanh trên có ⚙; thanh dưới Trang chủ · Sổ · [+] · Báo cáo · **Tài khoản** (cũ: … · Hộ `[ASSUMPTION — UX-Q5]`); tab Tài khoản = S24 + đoạn Quỹ; hub "Hộ và Cài đặt" sau ⚙ không có bottom-nav; sidebar năm mục; L đổi (Mẫu, Định kỳ, Thùng rác trong hub ở mọi cỡ cửa sổ); thứ tự Home mới và hai cột; Báo cáo có menu ⋮ và thứ tự mới; "Màn con và bottom-nav" thêm hub; đoạn mới "Đầu màn dành cho số liệu".
- Bảng A–M: A, B, C, L. Danh mục bề mặt: S12, S13, S20, các hàng "Hộ › X" thành "⚙ › X" / "Hộ và Cài đặt › X", S24/S29 thành tab Tài khoản, S37.
- S34: `settings-row`; desktop không còn thêm Templates, Recurring, Trash.
- Component Patterns: `top-app-bar`, `bottom-nav`, `sidebar-nav`, `period-selector`, `summary-card`; mới `summary-strip`, `scope-note`, `day-group`, `book-toolbar`, `settings-row`; `transaction-row`, `filter-chip`, "Tổng của kết quả", `toggle-switch`, `account-group-header`, `net-worth-chart`, `segmented-tabs`.
- §S11: thứ tự trường (Ghi chú lên trên Ngày giờ), picker Danh mục ≥ 60% + ô tìm, hàng mới "Tự mở Danh mục".
- §Accessibility: headings Home/Báo cáo, thứ tự S11, S12 thanh trên, đầu Sổ ghim. Bàn phím desktop: thứ tự Book, Bộ lọc.
- §Interaction › Lọc và tìm; §State › tài sản ròng < 3 Kỳ; HV-6, HV-8 (Lịch, Tổng kết), HV-11 (nút "Sửa", menu ⋮), HV-15 (S24 gốc tab Tài khoản, S26 thanh trên và thứ tự), HV-18, HV-19, HV-21; UJ-1, UJ-3, UJ-5; Responsive; UX-Q5 (nhãn thanh dưới đã chốt); bảng giả định thêm bốn hàng.

### epics.md

- Thêm **UX-DR428–UX-DR444** (sau UX-DR427): `summary-strip`, `scope-note`, `day-group` + hàng gọn, Kỳ gọn, đầu Sổ ghim, đầu Book desktop, Home theo việc, `page-layout`, Báo cáo số liệu trước, nút quản lý lên thanh trên, S12 thanh trên, S11 gọn, S24/S26 gọn, `settings-row`, tab Tài khoản, nút ⚙, route.
- Sửa (thêm ghi chú "[Sửa 08/12/2026, bố cục gọn]" ở cuối, giữ chữ cũ để truy vết): UX-DR41, 44, 46, 48, 73, 81, 120, 121, 123, 124, 126, 127, 128, 129, 138, 163, 168, 173, 176, 182, 244, 311, 364, 369, 376, 405.
- Danh sách epic và phần Epic 4: FR và UX-DR mới; danh sách story đã xong bị thay một phần (mục 9). Bảng FR: FR-7, FR-25.
- Thêm **Story 4.13–4.19** sau Story 4.12 (mục 6), có đoạn "Thứ tự làm".
- Story 11.2 (ô chọn trong khối ngày, "Chọn tất cả kết quả" cạnh "N Giao dịch khớp"), 11.3 (`day-note-card` trong khối), 11.5 (thứ tự Tab, popover Bộ lọc, `/` trên compact); ghi chú đầu Epic 12 và Epic 13.

### sprint-status.yaml

Thêm bảy khoá `backlog` sau `4-12-…`: `4-13-danh-sách-giao-dịch-gom-theo-ngày-và-thẻ-tổng-gọn`, `4-14-đầu-sổ-ghim-gọn-trên-điện-thoại-và-máy-tính`, `4-15-home-sắp-theo-việc-hay-làm`, `4-16-báo-cáo-và-ngân-sách-số-liệu-lên-trước`, `4-17-chi-tiết-và-form-giao-dịch-gọn`, `4-18-tài-khoản-tiền-quỹ-thành-viên-và-cài-đặt-gọn`, `4-19-tab-tài-khoản-ở-thanh-dưới-và-nút-hộ-và-cài-đặt`. Mọi trạng thái khác giữ.

### Không đổi

PRD, spine kiến trúc (AD-28 giữ nguyên), mockup (mục 3.4).

## 6. Từ đề xuất của rà soát tới story

| Rà soát (§3.4) | Đề xuất P | Story |
|---|---|---|
| 4.13 Danh sách và thẻ tổng gọn | P1, P2, P3, P4 | **4.13** Danh sách Giao dịch gom theo ngày và thẻ tổng gọn |
| 4.14 Đầu Sổ, Báo cáo, Home gọn | P7, P15 | **4.14** Đầu Sổ ghim gọn trên điện thoại và máy tính |
| 4.14 (Home) + 4.15 (P14) | P8, P14 | **4.15** Home sắp theo việc hay làm |
| 4.14 (Báo cáo) | P9, P5 phần Báo cáo/Ngân sách | **4.16** Báo cáo và Ngân sách: số liệu lên trước |
| 4.15 Màn phụ gọn | P6, P10 | **4.17** Chi tiết và form Giao dịch gọn |
| 4.15 Màn phụ gọn | P5 phần còn lại, P11, P12 | **4.18** Tài khoản tiền, Quỹ, Thành viên và Cài đặt gọn |
| Điều hướng | P13 | **4.19** Tab Tài khoản ở thanh dưới và nút Hộ và Cài đặt |

Vì sao bảy thay vì bốn: rà soát đã gợi ý tách 4.14; gom theo màn giúp mỗi phiên `bmad-build-auto` vừa sức và golden của một màn chỉ đổi ở một story. P14 (Home hai cột) đi cùng P8 vì cùng `home_body.dart`.

## 7. Danh sách giả định (chờ Vuong xác nhận)

1. Đầu Sổ không ghim khi cao hơn 40% cửa sổ (chữ lớn, màn ngang). (4.14)
2. Home › Số dư: nhóm mặc định thu gọn, trạng thái lưu theo Người dùng nhưng riêng với S24. (4.15)
3. Home hai cột khi vùng nội dung ≥ 960; ở desktop các nhóm Số dư mặc định mở. (4.15)
4. "Loại Giao dịch điều chỉnh" trong menu ⋮ giữ theo phiên xem (như công tắc cũ). (4.16)
5. "Gõ xong số tiền" = nút "Xong" trên thanh bàn phím số, hoặc Enter/Tab với bàn phím vật lý; trên web không nhận biết được trình đọc màn hình, chấp nhận là giới hạn đã biết. (4.17)
6. Biểu đồ tài sản ròng mặc định thu gọn, giữ trạng thái trong phiên; dưới 3 Kỳ không có biểu đồ (cũ: dưới 2 Kỳ có một điểm). (4.18)
7. Hub "Hộ và Cài đặt" và màn con của nó không có bottom-nav, không có [+]. (4.19)
8. Đường cũ `/household/accounts[/<id>]`, `/household/funds` chuyển tiếp tới tab Tài khoản; hub giữ path `/household` và màn con giữ path cũ. (4.19)
9. Nhãn tiếng Anh: "Accounts", "Household & settings", "Excludes transfers, others' private funds". (4.13, 4.19)

## 8. Cần kiểm trên điện thoại có Money Manager 4.13.3 (Phụ lục C của rà soát)

- Chạm một hàng ở Daily mở màn gì (chi tiết hay thẳng form sửa)? Hiện giữ S12 theo quyết định 2; nếu Money Manager mở thẳng form, Vuong quyết lại sau Story 4.17.
- Sau khi nhập số tiền, form có tự mở bảng Danh mục không, và mở bằng thao tác nào? Story 4.17 dùng nút "Xong"; nếu Money Manager tự mở ngay khi rời ô, chỉnh trigger trong spec của story.
- Chiều cao một hàng Daily và khoảng cách khối ngày, để so với minHeight 56 và `space-sm`.

## 9. Xung đột với story đã dựng

Các story dưới đây đã xong (hoặc đã dựng trên `auto/epic-10`); không mở lại, Story 4.13–4.19 sửa code và test của chúng. Chữ AC cũ trong epics.md giữ để truy vết; đọc theo đường mới.

| Story đã xong | Phần bị thay | Story thay |
|---|---|---|
| 1.4 | Thanh dưới năm tab có Hộ | 4.19 |
| 1.7, 1.11 | Bố cục Cài đặt (danh sách công tắc và nút) | 4.18 |
| 2.x (hub, Thành viên) | Hub là tab Hộ, có Tài khoản tiền và Quỹ; nút lớn "Tạo Lời mời" | 4.19, 4.18 |
| 3.4, 3.5 | Nút tạo lớn ở S24, S29; S24/S29 là màn con của Hộ | 4.18, 4.19 |
| 3.8 | Thứ tự trường S11 (Ngày giờ trước Ghi chú) | 4.17 |
| 3.10–3.12 | Nút Sửa/Xoá ở chân S12, dòng "Người sửa cuối" | 4.17 |
| 3.13 | Nút điều chỉnh số dư ở S26 | 4.18 |
| 3.x (Sổ Ngày) | Hàng ba dòng có nền và bóng riêng | 4.13 |
| 4.1, 4.2 | Dòng chú thích dưới period-selector; thẻ tổng to ở Sổ | 4.13 |
| 4.4 | Thẻ Tổng kết | 4.13 |
| 4.5 | Ô tìm và hàng chip luôn hiện dưới khoảng | 4.14 |
| 4.6, 4.7 | Thẻ tóm tắt Báo cáo, bộ chuyển Chi · Thu, công tắc điều chỉnh | 4.16 |
| 7.6 | Biểu đồ tài sản ròng mở sẵn ở đầu S24 | 4.18 |
| 9.x | Đường tới Nhập (Hộ › Cài đặt › Nhập) | 4.19 (⚙ › Cài đặt › Nhập) |
| 10.1, 10.2 | Nút lớn "Sửa Ngân sách" | 4.16 |
| 4.11 (chưa merge) | Heading "Ghi nhanh" giữ chữ, kiểu thành `label-lg` | 4.15 |
| 4.12 (chưa merge) | "Ngoài phạm vi: gom hàng của một ngày vào một thẻ" nay được làm | 4.13 |

Không mâu thuẫn với 4.11 (nút ghi Home, nút "+ Ghi giao dịch" ở sidebar vẫn ở đầu sidebar trước năm mục) và 4.12 (tiêu đề ngày vẫn chạm để ghi, vẫn đầu khối ngày; điền sẵn ở S26/S27 giữ).

## 10. Bàn giao

- **Phạm vi:** Moderate (sắp lại backlog Epic 4). Người làm: `run_epic.sh 4` (hoặc `--batch`) sau Story 4.12, theo thứ tự 4.13 → 4.19.
- **Thành công khi:**
  - 360 × 800, cỡ chữ 100%: Sổ › Ngày có ngày đầu ≤ y 260 và đầu Sổ ≤ 180; Báo cáo có biểu đồ ≤ y 320; Ngân sách dòng đầu ≤ y 260; S24 nhóm đầu ≤ y 220; S26 khối đầu ≤ y 330; Home thấy ≥ 3 hàng Giao dịch gần đây.
  - 1280 × 800: Book hàng tiêu đề bảng ≤ y 220 và ≥ 10 hàng; Home hai cột.
  - Thanh dưới Trang chủ · Sổ · [+] · Báo cáo · Tài khoản; ⚙ mở hub; S37 vẫn 3 chạm; đường cũ chuyển tiếp đúng; AD-28 không đổi.
  - Mọi chú thích phạm vi một dòng + ⓘ, nhãn đọc đầy đủ.
  - Sáng/tối và mọi chủ đề màu đạt tương phản; cỡ chữ 200% không cắt; không token mới, không hex.
  - Golden, test design-md, widget test, `layout_stress_test`, integration test trên Emulator qua.
