# Epic 1 Context: Mở app, đăng nhập và đồng ý — trên Android lẫn web

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Dựng khung dự án (Flutter Android + web PWA, hai môi trường Firebase, Functions TypeScript, CI) để người dùng đăng nhập bằng Google/email, đồng ý xử lý dữ liệu, chọn ngôn ngữ, cỡ chữ, sáng/tối, chủ đề màu (mặc định deepBlue) và thấy khung điều hướng đúng thiết kế. Chưa có Hộ (Epic 2), chưa có sổ (Epic 3): mọi đích điều hướng hiện trạng thái trống; sau đăng nhập vào màn tạm "Chưa có Hộ".

## Stories

- Story 1.1: Khung app Flutter chạy được trên Android và web
- Story 1.2: Hai môi trường Firebase và Emulator
- Story 1.2b: Bộ test Security Rules, khuôn Command và cảnh báo
- Story 1.3: Hệ thiết kế OurMoney trong app (token sáng/tối)
- Story 1.4: Khung điều hướng thích ứng theo kích thước màn hình
- Story 1.5: Đăng nhập bằng Google hoặc email
- Story 1.6: Đồng ý xử lý dữ liệu và lưu bằng chứng
- Story 1.7: Ngôn ngữ, định dạng số và ngày, cỡ chữ, giao diện sáng/tối
- Story 1.8: Đăng xuất sạch dữ liệu trên máy
- Story 1.9: Bản web cài được như app (PWA)
- Story 1.10: Cấu hình từ xa và bắt buộc cập nhật
- Story 1.11: Chủ đề màu deepBlue mặc định và bộ chọn chủ đề

## Requirements & Constraints

- Một tài khoản dùng đồng thời trên Android và web; đăng xuất không bao giờ âm thầm bỏ thay đổi chưa đồng bộ.
- Chưa đồng ý mục xử lý cốt lõi thì không vào app; bằng chứng đồng ý ghi ai, lúc nào, phiên bản điều khoản. Bản tiếng Việt văn bản pháp lý có giá trị.
- Analytics và báo lỗi tắt tới khi có đồng ý; không thu Advertising ID; không gửi số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ.
- Tiếng Việt hoàn chỉnh; ngôn ngữ thiết bị không hỗ trợ → tiếng Việt; chuỗi người dùng nhập hiện nguyên văn.
- Số/ngày theo ngôn ngữ giao diện, tách khỏi tiền tệ (vi `20.000 ₫`, `24/11/2026`; en `₫20,000`, `Nov 24, 2026`). Ô nhập VND coi `.` và `,` đều là phân cách nghìn.
- Chủ đề màu: mặc định deepBlue; 5 chủ đề miễn phí (deepBlue, bigStone, money, indigoM3, sakura) bắt buộc đạt ngưỡng tương phản ở cả sáng lẫn tối; chủ đề không đạt thì không đưa vào danh sách. Chủ đề trả phí hiện khoá "Premium · sắp có", không có nút mua.
- Cỡ chữ 100–200%; không vỡ ở 200%, rộng 360px, chữ dài hơn ~40%; web reflow tới 320 CSS px.

## Technical Decisions

- **Phân lớp:** `lib/app|presentation|domain|data/firestore|data/memory|services|services/impl|l10n`, `web/`, `functions/` (Node 24). Chỉ `data/` và `services/impl/` import SDK Firebase; CI kiểm import. Thư mục tính năng liên quan: `auth`, `settings`, `consent`.
- **Lõi dùng chung (1.1, epic sau tái dùng):** `Result<T, Failure>` sealed đủ 7 loại (cần mạng, không đủ quyền, không tìm thấy, xung đột, bị từ chối khi đồng bộ, dữ liệu không hợp lệ, cần đồng ý lại), thông điệp từ ARB; helper UUID v7 và UUID v5.
- **Flavor:** `prod` = `com.ourmoney.app`, `dev` = `com.ourmoney.app.dev`; tên hiển thị tạm "OurMoney" từ resource/ARB.
- **Firebase:** project `dev`/`prod` ở `asia-southeast1`, Blaze, cảnh báo ngân sách; database `(default)`; App Check bật. Mọi test tự động chạy trên Emulator; flavor `dev` trỏ Emulator bằng cờ cấu hình.
- **Rules:** mặc định từ chối; `consents`, `audit_log`, `config/app` chỉ máy chủ ghi; mỗi rule có test ở `test/rules/`.
- **Command:** callable camelCase, cần mạng; khuôn chung kiểm đăng nhập, ghi `server_updated_at` và `audit_log` (không dữ liệu nhạy cảm), log có cấu trúc, service account tối thiểu, Secret Manager. `recordConsent` ghi mỗi mục đích một `consents/{id}` (`uid`, `purpose`, `policy_version`, `locale`, `accepted`, giờ máy chủ, nền tảng, phiên bản app); `policy_version` tăng → `Failure` cần đồng ý lại.
- **ErrorReporter:** một interface gắn ở gốc `app/` cho lỗi Flutter, `PlatformDispatcher`, zone; Android Crashlytics, web Crashlytics interop hoặc Sentry.
- **Dữ liệu trên máy:** cache Firestore persistent, không giới hạn; web "Máy dùng chung" dùng cache bộ nhớ. Đăng xuất: `terminate` + `clearPersistence`, xoá token push. Android `allowBackup=false`.
- **Web:** Cloudflare Workers Static Assets, preview theo nhánh trỏ `dev`; Google sign-in popup; semantics bật khi khởi động; `textScaler` áp một lần ở gốc; service worker cache vỏ app theo build.
- **Cấu hình:** `FeatureFlags` (Remote Config, khoá `snake_case`: `min_app_version`, `backend_provider`, cờ, giới hạn Gói) có mặc định đóng gói; `config/app.min_write_schema` cho Rules; cài đặt người dùng ở `users/{uid}`.
- **Chủ đề (1.11):** `flex_color_scheme` 9.0.0 ghim đúng phiên bản; `FlexThemeData.light/dark` từ `FlexScheme`, mặc định `deepBlue`; mọi tham số dùng chung (surface mode, blend level, sub-theme) nằm một chỗ trong `lib/presentation/theme/`; chỉ sakura chỉnh riêng `primary`/`on-primary` (giữ tông hồng). Token ngữ nghĩa (Thu, Chi, Chuyển khoản, chờ đồng bộ, biểu đồ, lỗi) vẫn lấy từ file token, không đổi theo chủ đề; màu thương hiệu/nền lấy từ `ColorScheme`, không hex riêng. Lưu `users/{uid}.theme_scheme` (chuỗi ngắn; Rules cho chính chủ ghi, có test). Tên không biết hoặc chủ đề trả phí hết quyền → hiện deepBlue nhưng giữ giá trị đã lưu. Quyền qua port `ThemeEntitlement` trong `domain/` (P1–P2 adapter luôn "Miễn phí"). Sáng/Tối/Hệ thống và màu Thu/Chi độc lập với chủ đề.
- **CI:** format, analyze, test (cả golden), `osv-scanner`, lint/test `functions/`; AAB `--obfuscate --split-debug-info`, web minify; job đẩy Play tắt tới Epic 5.

## UX & Interaction Patterns

- Token DESIGN.md sáng + `-dark`; thành phần chỉ dùng key gốc, không hex ngoài file token. Focus ring 2+2px; vùng chạm ≥ 48dp; giảm chuyển động → mờ dần.
- < 840dp: `top-app-bar` + `bottom-nav` 5 ô (Trang chủ · Sổ · [+] · Báo cáo · Hộ); ≥ 840dp: `sidebar-nav`. Đổi lớp giữ trạng thái màn.
- S1 đăng nhập (lỗi không lộ email có tồn tại); S2 đồng ý; S5 "Thêm vào màn hình chính" chỉ Safari iPhone; S7 chặn khi dưới `min_app_version`; S36 xác nhận đăng xuất.
- S34 Cài đặt › Hiển thị có lưới "Chủ đề màu": mỗi ô có tên và mẫu màu theo chế độ đang dùng, deepBlue nhãn "Mặc định", dấu chọn, 5 chủ đề miễn phí xếp đầu; đổi ngay không tải lại, chuyển màu mượt (tắt khi giảm chuyển động). Chủ đề trả phí: ô khoá, chạm mở sheet "Premium · sắp có".

## Cross-Story Dependencies

- 1.1 là nền; 1.2 cần 1.1; 1.2b cần Emulator của 1.2; 1.10 trên web cần service worker của 1.9.
- 1.6 chèn S2 trước màn tạm của 1.5 và bật báo lỗi/Analytics; Epic 2 thay màn tạm bằng S3.
- 1.8 dùng port đếm thay đổi chờ đồng bộ (luôn 0 ở epic này); Epic 3 nối vào outbox.
- 1.11 xây trên token/theme của 1.3, màn Cài đặt › Hiển thị và chế độ sáng/tối của 1.7, khung Rules/test của 1.2b; golden mọi màn hình phải sinh lại với deepBlue. Màu Thu/Chi tuỳ chỉnh ở Story 13.1 áp lên mọi chủ đề.
- Trang chính sách bảo mật và tên hiển thị chốt ở Epic 5.
