# Addendum — OurMoney PRD

Tài liệu này giữ các ghi chú kỹ thuật cho bước kiến trúc và thiết kế giải pháp; các ghi chú này không thuộc PRD. Nguồn chính: [docs/tong-quan-ky-thuat.md](../../../../docs/tong-quan-ky-thuat.md) (mục 5–12). Chi tiết đầy đủ ở [extract-tong-quan-ky-thuat.md](extract-tong-quan-ky-thuat.md) phần B.

**Cần chốt ở bước kiến trúc:**
- Vùng đặt dữ liệu (Q13) — [§5](#5-câu-hỏi-cần-chốt-trước-kiến-trúc)
- Cách thực thi giới hạn và quyền lợi Gói ở máy chủ — [§4](#4-bảo-mật-sao-lưu-và-đổi-backend)
- Riêng tư Quỹ riêng — [§4](#4-bảo-mật-sao-lưu-và-đổi-backend)
- Mô hình entitlement (Gói đi theo người mua) — [§3](#3-mô-hình-dữ-liệu)
- Gọi Trợ lý AI qua máy chủ và chọn mô hình — [§8](#8-trợ-lý-ai-fr-37fr-42--gợi-ý-cho-kiến-trúc)
- Các câu hỏi mô hình dữ liệu — [§5](#5-câu-hỏi-cần-chốt-trước-kiến-trúc)

## 1. Quyết định công nghệ

Theo tài liệu kỹ thuật mục 5, trừ các dòng ghi "Bổ sung từ PRD".

- **App:** Flutter, Dart 3, Riverpod — một bộ mã cho Android, iOS, web. Lý do: Chủ sản phẩm có khoảng 1 năm kinh nghiệm Flutter; một bộ mã cho cả ba nền tảng.
- **Đăng nhập:** Firebase Auth (miễn phí tới 50.000 người dùng/tháng). Supabase và Cloudflare chấp nhận JWT của Firebase, nên giữ Firebase Auth làm nguồn đăng nhập khi đổi backend (NFR-7).
- **Dữ liệu:** Cloud Firestore — có sẵn offline và realtime (FR-20, NFR-1, NFR-2). Hạn mức miễn phí mỗi ngày: 1 GiB lưu trữ, 50.000 lượt đọc, 20.000 lượt ghi.
- **Vùng đặt dữ liệu:** chưa chốt, xem §5 (Q13).
- **Máy chủ:** Cloud Functions chỉ nhận webhook (xác minh Gói trả phí; ngân hàng ở backlog). Cần gói Blaze (trả theo mức dùng) của Firebase.
- **Khác:** Remote Config (FR-36), Crashlytics + Analytics (NFR-8), FCM (FR-28, FR-29), AdMob (FR-35, chỉ mobile, từ P3), RevenueCat gộp Google Play Billing + App Store IAP (FR-33).
- **Cloudflare:** Registrar (gia hạn theo giá gốc, không tăng giá), Pages (host bản web và website công khai FR-48, không giới hạn băng thông), Email Routing (chuyển email tên miền về Gmail).
- **Website công khai (FR-48):** host trên Cloudflare Pages cùng tên miền. Tên miền phải trùng developer website khai báo trên Google Play/App Store. Từ P3, AdMob yêu cầu file `app-ads.txt` đặt ở gốc tên miền đó (ví dụ `https://<tên-miền>/app-ads.txt`), có dòng khai báo publisher ID của AdMob; thiếu file này thì doanh thu quảng cáo bị hạn chế.
- **Bổ sung từ PRD:** Cloud Storage cho ảnh hoá đơn (FR-19) — chưa có trong tài liệu kỹ thuật mục 5 và mục 12.

### Phương án đã loại và lý do
- **Supabase (+PowerSync):** gói miễn phí bị tạm dừng sau 7 ngày ít hoạt động, không có backup, phải tự ghép đồng bộ. Supabase là đích ưu tiên nếu sau này cần báo cáo mạnh.
- **Supabase Auth + Turso:** phải dùng hai nhà cung cấp; Supabase vừa mua Turso.
- **Cloudflare Workers + Durable Objects:** rẻ nhất khi đông người dùng, nhưng phải tự viết đồng bộ, xử lý xung đột và đăng nhập.

## 2. Kiến trúc

- App/web đọc và ghi thẳng vào Firestore qua cache offline. Functions chỉ ghi quyền lợi Gói (và Giao dịch nháp khi làm backlog). Ngoại lệ có chủ đích, cần chốt ở bước kiến trúc: Trợ lý AI gọi qua máy chủ (§8).
- **Mã Flutter:** `presentation/ → domain/ (entities, usecases, repository interfaces) → data/ (firestore, supabase sau này, memory) + services/ (+impl/) + app/ (DI chọn adapter theo feature flag)`.
- Chỉ `data/` và `services/impl/` được import SDK Firebase/AdMob/RevenueCat. Không gọi Firebase SDK trong widget. Test nghiệp vụ trên adapter in-memory; contract test dùng chung cho mọi adapter.
- Dùng sealed class cho loại Giao dịch (Thu, Chi, Chuyển khoản nội bộ) và trạng thái đồng bộ (chờ, đã đồng bộ, lỗi) — theo tài liệu kỹ thuật mục 7.

## 3. Mô hình dữ liệu

Theo tài liệu kỹ thuật, trừ các dòng "Thay đổi do PRD" và "Trường cần thêm".

- Gom theo Hộ, thiết kế như bảng SQL: `users`, `households` (plan, premium_until), `members` (role, joined_at), `accounts`, `funds` (scope shared/personal, owner_uid), `categories` (kind, parent_id), `transactions` (kind, amount, account_id, to_account_id, fund_id, category_id, occurred_at, note, source, created_by), `inbox`, `monthly_summaries/{yyyy-mm}`.
- Quy ước: UUID v7 do app sinh; thời gian UTC ISO 8601; `created_at/updated_at/deleted_at/schema_version`; liên kết bằng ID chuỗi, không dùng document reference.
- **Thay đổi do PRD:** lưu số tiền theo đơn vị nhỏ nhất kèm mã tiền tệ ngay từ P1 (FR-11); cần lưu Lịch sử sửa (FR-15), bằng chứng đồng ý (CR-1, CR-8), Lời mời có hạn (FR-4).
- **Trường cần thêm (gợi ý; cần chốt ở bước kiến trúc):**
  - `households.plan`: `free` | `premium` | `ai_ultra_plus`, chỉ máy chủ ghi; suy ra từ các Gói đang áp (Hộ hưởng Gói cao nhất, FR-33).
  - Quyền lợi Gói gắn với **người mua**, không gắn với Hộ (FR-33): bản ghi entitlement theo `purchaser_uid` + `applied_household_id` (null = chưa áp). RevenueCat `app_user_id` nên là uid Firebase của người mua, để chuyển Gói giữa các Hộ không phụ thuộc thiết bị.
  - `members`:
    - trạng thái `write_locked` cho Người ghi tạm khoá (FR-34) và lựa chọn của Chủ hộ về Người ghi giữ quyền ghi;
    - `is_child` cho Thành viên trẻ em (FR-47) kèm tham chiếu bằng chứng đồng ý.
  - `funds`: `archived` (FR-13), `read_only_reason` khi Quỹ chung vượt giới hạn Gói.
  - Lời mời đang chờ chiếm chỗ theo Vai trò (FR-4): cần đếm được chỗ đang giữ ở máy chủ.

## 4. Bảo mật, sao lưu và đổi backend

- Security Rules chỉ kiểm tra quyền theo Vai trò, không chứa logic nghiệp vụ. `plan`/`premium_until` và entitlement chỉ Functions ghi. Secret nằm trong Secret Manager. Bật App Check.
- **Giới hạn và quyền lợi Gói (FR-4, FR-13, FR-19, FR-33, FR-34) phải được thực thi ở máy chủ**, không chỉ ở app — cần kiến trúc quyết định cách thực thi mà không đưa nghiệp vụ vào Rules. Hạn mức Lượt AI (FR-40) xem §8.
- **Riêng tư Quỹ riêng (FR-13) phải được thực thi ở máy chủ.**
  - Lý do: Security Rules của Firestore chỉ cho phép hoặc chặn đọc cả document, không ẩn được từng trường, nên không thể để tên Quỹ riêng nằm trong document mà mọi Thành viên đọc được.
  - Các bề mặt phải kín:
    - document Quỹ riêng;
    - `fund_id` trên Giao dịch;
    - Lịch sử sửa (giá trị trước/sau);
    - `monthly_summaries` và mọi bảng tổng hợp theo Quỹ;
    - file xuất;
    - dữ liệu gửi Trợ lý AI;
    - thông báo đẩy.
  - Hướng gợi ý: tách tên và số dư Quỹ riêng ra document/collection chỉ chủ Quỹ đọc được (Chủ hộ cũng không đọc được); Quỹ riêng lưu trữ ẩn danh khi chủ Quỹ rời Hộ thì không còn ai đọc được (FR-6); Giao dịch chỉ mang ID mờ; bảng tổng hợp cho người khác chỉ có dòng gộp "Quỹ riêng". Cần chốt ở bước kiến trúc.
- **Sao lưu (NFR-9):** Sao lưu Firestore định kỳ, hoặc đẩy sang BigQuery (cũng là đường làm báo cáo nặng, §5). Thời gian giữ bản sao lưu phải khớp thời hạn xoá (PRD Q7).
- **Quy trình đổi backend 6 bước:**
  1. Dựng backend mới, viết adapter và contract test.
  2. Phát hành app chứa cả hai adapter, nâng `min_app_version`.
  3. Nạp dữ liệu sang backend mới, giữ nguyên UUID.
  4. Ghi song song vào cả hai, vẫn đọc từ Firestore, đối soát.
  5. Chuyển đọc theo nhóm Hộ 5% → 50% → 100%; cờ `backend_provider` đặt **theo từng Hộ**; nếu lỗi, đổi cờ về `firestore`.
  6. Tắt ghi vào Firestore, giữ lại bản sao lưu.

## 5. Câu hỏi cần chốt trước kiến trúc

- **Vùng đặt dữ liệu (câu hỏi mở PRD Q13):** ứng viên `asia-southeast1` (Singapore) để độ trễ thấp với Người dùng VN. Vùng phải chốt trước khi tạo dự án vì không đổi được sau đó. Vùng quyết định nội dung hồ sơ chuyển dữ liệu ra nước ngoài (CR-6) và ảnh hưởng ngưỡng đồng bộ ≤ 5 giây (NFR-2). Cần kiểm tra: hạn mức miễn phí và giá của vùng đơn có giống vùng đa khu vực không?
- **Kỳ tuỳ chỉnh (FR-23):** `monthly_summaries/{yyyy-mm}` đang tính theo tháng dương lịch, sẽ sai khi Hộ chọn ngày bắt đầu Kỳ khác ngày 1, và phải tính lại khi Hộ đổi ngày bắt đầu.
- **Báo cáo trên NoSQL (rủi ro PRD §11):** báo cáo theo Kỳ tuỳ chỉnh, theo Người tạo (FR-24), theo Dòng tách (FR-18), Báo cáo nâng cao (FR-27) khó làm và tốn lượt đọc trên Firestore. Cách giảm theo tài liệu kỹ thuật: tính trên máy, bảng tổng hợp, phân trang; khi lớn thì đẩy sang BigQuery hoặc đổi backend sang Supabase (§1, §4).
- **Dòng tách (FR-18):** lưu `splits[]` trong Giao dịch, và báo cáo tính theo dòng thế nào?
- **Giao dịch định kỳ (FR-17):** Nên sinh Giao dịch định kỳ ở đâu để các thiết bị không sinh trùng, mà không đặt nghiệp vụ vào trigger? Một hướng: ID xác định từ quy tắc + ngày.
- **Loại Tài khoản tiền mới (FR-9, FR-10):** `loan`, `savings`, `receivable`; ngày sao kê, hạn thanh toán, trả góp.
- **Ảnh hoá đơn (FR-19):** Cloud Storage, chi phí, giới hạn dung lượng.
- **Định dạng file xuất Money Manager trên Android (FR-30):** cần file mẫu thật.
- **Riêng tư Quỹ riêng (FR-13):** mô hình dữ liệu theo §4.
- **Gói đi theo người mua (FR-33, FR-34):** mô hình entitlement theo §3; xử lý khi người mua rời Hộ, chuyển Gói, xoá tài khoản; Hộ được áp hai Gói.
- **Định dạng file xuất JSON (FR-31, FR-49):** dùng `schema_version` thế nào để khôi phục được qua các phiên bản?

## 6. Chi phí dự kiến

- Năm đầu khoảng 135 USD nếu lên cả hai store; 35,5 USD nếu chưa lên iOS (theo PRD §9.1, iOS lùi tới P3).
  - Tên miền .com: 10,46 USD/năm.
  - Google Play: 25 USD một lần.
  - Apple Developer: 99 USD/năm.
- Firebase 0 USD trong hạn mức miễn phí. Với 10.000 Người dùng/ngày, mỗi người 200 lượt đọc, chi phí ước tính khoảng 20 USD/tháng.
  - **Giả định tính chi phí (theo tài liệu kỹ thuật mục 12):** mỗi Người dùng 50–200 lượt đọc/ngày; khi vượt hạn mức miễn phí, khoảng 0,03 USD/100.000 lượt đọc (kiểm lại theo vùng đã chọn, Q13); phí RevenueCat cho tài khoản cá nhân chưa rõ (PRD Q6); phí Casso/SePay (backlog) dự kiến bù bằng doanh thu Gói trả phí.
- Đặt cảnh báo ngân sách ngay khi chuyển sang gói Blaze.

## 7. Bối cảnh thị trường và pháp lý

Xem [research-landscape.md](research-landscape.md). Các điểm đã dùng trong PRD:
- **Điểm khác biệt:** đối thủ đã có tính năng đọc thông báo, nên OurMoney định vị bằng sổ chung có phân quyền.
- **Giá:** khoảng giá thuê bao app tài chính ở VN.
- **Pháp lý:** NĐ 356 xếp dữ liệu ngân hàng là nhạy cảm; dùng hạ tầng ngoài VN là chuyển dữ liệu ra nước ngoài.
- **Cho backlog F10:** Google Play yêu cầu thông báo rõ trong app trước khi xin quyền đọc thông báo; từ Android 15 thông báo chứa OTP bị ẩn nội dung với app bên thứ ba.

## 8. Trợ lý AI (FR-37…FR-42) — gợi ý cho kiến trúc

- **Gọi AI ở máy chủ, không gọi thẳng từ app:** khoá API không nằm trong app; máy chủ đếm Lượt AI (FR-40) trước khi gọi, nên app bị can thiệp cũng không vượt được hạn mức. Đây là ngoại lệ có chủ đích với nguyên tắc "Functions chỉ nhận webhook" ở §1; cần chốt ở bước kiến trúc.
- **Mô hình cần có:** hiểu tiếng Việt đời thường, đọc ảnh (hoá đơn), trả kết quả có cấu trúc (JSON theo schema Giao dịch đề xuất). Ứng viên: dòng Claude của Anthropic (Haiku cho tin nhắn để rẻ và nhanh, Sonnet cho ảnh hoá đơn khó) hoặc nhà cung cấp tương đương. Chọn ở bước kiến trúc, dựa trên chi phí mỗi Lượt AI và độ chính xác trên bộ hoá đơn VN thật.
- **Đầu vào gửi cho mô hình (tối thiểu, khớp CR-9):** câu nhắn hoặc ảnh; tên Danh mục, Tài khoản tiền, Quỹ chung và Quỹ riêng của chính Người dùng gửi tin (FR-13), Mẫu giao dịch của Hộ; ánh xạ học từ thói quen (FR-41); giờ hiện tại theo múi giờ VN. Không gửi lịch sử Giao dịch đầy đủ, số dư hay tên Thành viên.
- **Trích số tiền:** nên tách phần chuẩn hoá số tiền đời thường ("20k", "1tr2", "500 cành") thành bước xác định (quy tắc) và đối chiếu với kết quả của mô hình, để giảm sai số tiền — lỗi nghiêm trọng nhất.
- **Học thói quen (FR-41):** lưu ánh xạ "từ khoá → Danh mục" theo Hộ từ các lần Người dùng sửa, gửi kèm làm gợi ý; không cần fine-tune.
- **Mô hình dữ liệu:** Giao dịch có `source` thêm giá trị `ai`; cần bảng đếm Lượt AI theo Hộ theo ngày (múi giờ VN); lưu `confirmed_by`; lịch sử trò chuyện có hạn xoá 30 ngày.
- **Chi phí:** cần ước tính chi phí mỗi Lượt AI (tin nhắn, ảnh) trước khi chốt giá Premium và AI Ultra Plus. Hai mốc khác nhau: **trần** chi phí mỗi Hộ Premium là chi phí của 50 Lượt AI/ngày × 30 ngày, và phải thấp hơn giá Gói; SM-C4 đo chi phí **trung bình** mỗi Hộ ở từng Gói so với doanh thu của Gói. Khi có số, bổ sung vào §6.
- **Offline:** Trợ lý AI không hoạt động offline; app chuyển sang form ghi tay.

## 9. Đa ngôn ngữ (FR-43…FR-46) — gợi ý cho kiến trúc

- Dùng cơ chế bản địa hoá chuẩn của Flutter (`flutter_localizations` + `intl`, file ARB) ngay từ P1; cấm chuỗi hiển thị viết cứng trong widget (thêm vào quy ước mã ở §2).
- Ngôn ngữ giao diện lưu ở hồ sơ `users` để đồng bộ giữa các thiết bị và để máy chủ gửi thông báo đẩy, email đúng ngôn ngữ.
- Định dạng số tiền và ngày theo locale (`intl` `NumberFormat`, `DateFormat`), tách khỏi `currency` của Tài khoản tiền.
- Bộ Danh mục mặc định cần có bản theo từng ngôn ngữ; chọn bản theo ngôn ngữ người tạo Hộ lúc tạo, sau đó lưu như dữ liệu thường.
- Trợ lý AI: truyền ngôn ngữ giao diện vào yêu cầu gửi mô hình để trả lời đúng ngôn ngữ; bộ chuẩn hoá số tiền (§8) cần hiểu cả cách viết tiếng Anh (`20k`, `$5`, `1.2m`).
- Thêm ngôn ngữ mới = thêm file ARB + bản Danh mục mặc định + bản văn bản pháp lý; có thể cân nhắc tải bản dịch qua Remote Config sau này.

## 10. Bản web trên iPhone ở P1–P2 (FR-21) — gợi ý cho kiến trúc

Một người lớn trong gia đình Chủ sản phẩm dùng iPhone và ghi sổ qua bản web cho tới khi có app iOS ở P3. Các giới hạn cần thiết kế quanh:
- **Lưu trữ offline:** cache offline của Firestore trên web dùng IndexedDB. Nếu Người dùng không mở trang web trong 7 ngày, Safari có thể xoá dữ liệu mà script của trang đã lưu, trừ web app đã thêm vào màn hình chính. Nếu dữ liệu bị xoá khi còn Giao dịch chưa đồng bộ, app vi phạm NFR-1. Vì vậy, luồng làm quen trên iPhone nên hướng dẫn "Thêm vào màn hình chính", và app nên cảnh báo khi còn Giao dịch chưa đồng bộ lâu.
- **Khoá app (FR-2):** PIN chạy trên mọi trình duyệt; sinh trắc học qua WebAuthn chỉ khi trình duyệt hỗ trợ.
- **Thông báo đẩy (FR-28, FR-29, P2):** trên iPhone chỉ nhận được khi web app đã thêm vào màn hình chính (iOS 16.4 trở lên) và Người dùng cho phép.
- **Widget (FR-22):** không có trên bản web.
- **Ghi nhanh (FR-16):** bố cục một cột, nút ghi trong tầm ngón cái, bàn phím số mở sẵn ở ô số tiền.
