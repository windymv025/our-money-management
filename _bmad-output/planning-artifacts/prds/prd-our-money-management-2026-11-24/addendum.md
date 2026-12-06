# Addendum — OurMoney PRD

Tài liệu này giữ các ghi chú kỹ thuật không thuộc PRD, dành cho bước kiến trúc và thiết kế giải pháp. Nguồn chính: [docs/tong-quan-ky-thuat.md](../../../../docs/tong-quan-ky-thuat.md) (mục 5–12). Chi tiết đầy đủ ở [extract-tong-quan-ky-thuat.md](extract-tong-quan-ky-thuat.md) phần B.

> **Cập nhật 26/11/2026 — đã qua bước kiến trúc.** Mọi mục "cần chốt ở bước kiến trúc" trong addendum này đã được trả lời trong [ARCHITECTURE-SPINE.md](../../architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md); mỗi mục ghi AD tương ứng. Khi addendum và spine khác nhau, theo spine. Các ghi chú dữ liệu ở §3, §5, §11 là gợi ý trước kiến trúc; tên trường chính thức theo spine.

**Đã chốt ở bước kiến trúc:**
- Vùng đặt dữ liệu (Q13): `asia-southeast1` (AD-16) — [§5](#5-câu-hỏi-cần-chốt-trước-kiến-trúc)
- Cách thực thi giới hạn và quyền lợi Gói ở máy chủ: qua Command, chi tiết để tới P3 (AD-5, Deferred) — [§4](#4-bảo-mật-sao-lưu-và-đổi-backend)
- Mô hình entitlement (Gói đi theo người mua): để tới P3 (Deferred) — [§3](#3-mô-hình-dữ-liệu)
- Quỹ là Tài khoản tiền loại Quỹ (PRD FR-13): mô hình `accounts` và cách giữ kín Quỹ riêng ở máy chủ: hai vùng dữ liệu và bí danh `pf:` (AD-3, AD-4) — [§3](#3-mô-hình-dữ-liệu), [§4](#4-bảo-mật-sao-lưu-và-đổi-backend)
- Gọi Trợ lý AI qua máy chủ: một Command proxy (AD-5); chọn mô hình để tới P3 (Deferred) — [§8](#8-trợ-lý-ai-fr-37fr-42--gợi-ý-cho-kiến-trúc)
- Nhắc ghi sổ trên bản web qua thông báo đẩy từ máy chủ: Command chạy theo lịch `sendDueReminders` (AD-5, AD-18) — [§10](#10-bản-web-trên-iphone-ở-p1p2-fr-21--gợi-ý-cho-kiến-trúc)
- Các câu hỏi mô hình dữ liệu: AD-7…AD-13, AD-19; Dòng tách (FR-18) để tới P2 — [§5](#5-câu-hỏi-cần-chốt-trước-kiến-trúc)
- Trường dữ liệu cho các tính năng ngang bằng Money Manager (thẻ, Trả góp, Chuyển khoản khác tiền tệ): AD-8, AD-10 — [§11](#11-đối-chiếu-money-manager-2026-11-25)

**Việc phải làm trước bước kiến trúc:** Chủ sản phẩm kiểm tra trên máy đang dùng Money Manager cách tính số phải trả của thẻ khi có Trả góp (FR-9) và cách hiện Chuyển khoản tính như Chi (FR-50), vì hai điểm này quyết định cách tính báo cáo. (Bảng `monthly_summaries` đã bỏ ở bước kiến trúc, AD-2; việc kiểm tra vẫn cần trước khi build FR-9 và FR-50.)

## 1. Quyết định công nghệ

Theo tài liệu kỹ thuật mục 5, trừ các dòng ghi "Bổ sung từ PRD".

- **App:** Flutter, Dart 3, Riverpod. Lý do: một bộ mã cho cả Android, iOS, web; Chủ sản phẩm có khoảng 1 năm kinh nghiệm Flutter.
- **Đăng nhập:** Firebase Auth (miễn phí tới 50.000 người dùng/tháng). Supabase và Cloudflare chấp nhận JWT của Firebase, nên giữ Firebase Auth làm nguồn đăng nhập khi đổi backend (NFR-7).
- **Dữ liệu:** Cloud Firestore — có sẵn offline và realtime (FR-20, NFR-1, NFR-2). Hạn mức miễn phí mỗi ngày: 1 GiB lưu trữ, 50.000 lượt đọc, 20.000 lượt ghi.
- **Vùng đặt dữ liệu:** `asia-southeast1` (Singapore) cho Firestore, Functions và Storage (AD-16, giải Q13).
- **Máy chủ:** Cloud Functions viết bằng TypeScript, theo mẫu **Command** (AD-5): mọi thao tác vượt ranh giới tin cậy (tạo Hộ, Lời mời, đổi Vai trò, xoá/rời Hộ, chuyển quyền Chủ hộ, xoá Hộ, xoá tài khoản, ghi đồng ý, nhắc ghi sổ cho bản web) là callable hoặc scheduled Function; từ P3 thêm webhook xác minh Gói và proxy Trợ lý AI. Không trigger Firestore nào chứa nghiệp vụ. Thay nguyên tắc cũ "Functions chỉ nhận webhook". Gói Blaze (trả theo mức dùng) bật ngay khi tạo project (AD-16).
- **Khác:** Remote Config (FR-36), Crashlytics + Analytics (NFR-8), FCM (FR-28, FR-29), AdMob (FR-35, chỉ mobile, từ P3), RevenueCat gộp Google Play Billing + App Store IAP (FR-33).
- **Cloudflare:** Registrar (gia hạn theo giá gốc, không tăng giá), Workers Static Assets (host bản web và website công khai FR-48; thay Cloudflare Pages, AD-18), Email Routing (chuyển email tên miền về Gmail).
- **Website công khai (FR-48):** host trên Cloudflare Workers Static Assets cùng tên miền (AD-18). Tên miền phải trùng developer website khai báo trên Google Play/App Store. Từ P3, AdMob yêu cầu file `app-ads.txt` đặt ở gốc tên miền đó (ví dụ `https://<tên-miền>/app-ads.txt`), có dòng khai báo publisher ID của AdMob; thiếu file này thì doanh thu quảng cáo bị hạn chế.
- **Bổ sung từ PRD:** Cloud Storage cho ảnh hoá đơn (FR-19) — chưa có trong tài liệu kỹ thuật mục 5 và mục 12.

### Phương án đã loại và lý do
- **Supabase (+PowerSync):** gói miễn phí bị tạm dừng sau 7 ngày ít hoạt động, không có sao lưu, phải tự ghép đồng bộ. Supabase là đích ưu tiên nếu sau này cần báo cáo mạnh.
- **Supabase Auth + Turso:** phải dùng hai nhà cung cấp; Supabase vừa mua Turso.
- **Cloudflare Workers + Durable Objects:** rẻ nhất khi đông người dùng, nhưng phải tự viết đồng bộ, xử lý xung đột và đăng nhập.

## 2. Kiến trúc

- App/web đọc và ghi thẳng vào Firestore qua cache offline. Functions chỉ ghi quyền lợi Gói (và Giao dịch nháp khi làm backlog), trừ hai ngoại lệ có chủ đích ở §1 (Trợ lý AI, §8; nhắc ghi sổ cho bản web, §10).
- **Mã Flutter:** `presentation/ → domain/ (entities, usecases, repository interfaces) → data/ (firestore, supabase sau này, memory) + services/ (+impl/) + app/ (DI chọn adapter theo feature flag)`.
- Chỉ `data/` và `services/impl/` được import SDK Firebase/AdMob/RevenueCat. Không gọi Firebase SDK trong widget. Test nghiệp vụ trên adapter in-memory; contract test dùng chung cho mọi adapter.
- Dùng sealed class cho loại Giao dịch (Thu, Chi, Chuyển khoản nội bộ) và trạng thái đồng bộ (chờ, đã đồng bộ, lỗi) — theo tài liệu kỹ thuật mục 7.

## 3. Mô hình dữ liệu

Theo tài liệu kỹ thuật, trừ các dòng "Thay đổi do PRD" và "Trường cần thêm".

- Gom theo Hộ, thiết kế như bảng SQL: `users`, `households` (plan, premium_until), `members` (role, joined_at), `accounts`, `categories` (kind, parent_id), `transactions` (kind, amount, account_id, to_account_id, category_id, occurred_at, note, source, created_by), `inbox`, `monthly_summaries/{yyyy-mm}` (đã bỏ ở bước kiến trúc: không lưu bảng tổng hợp ở P1, AD-2). Mô hình chính thức: Firestore path tree và ERD trong spine.
- Quy ước: UUID v7 do app sinh; thời gian UTC ISO 8601; `created_at/updated_at/deleted_at/schema_version`; liên kết bằng ID chuỗi, không dùng document reference.
- **Thay đổi do PRD:**
  - Lưu số tiền theo đơn vị nhỏ nhất của từng tiền tệ (VND: 0 chữ số thập phân; USD, EUR: 2) kèm mã tiền tệ ngay từ P1 (FR-11, FR-45).
  - Cần lưu Lịch sử sửa (FR-15), bằng chứng đồng ý (CR-1, CR-8), Lời mời có hạn (FR-4).
  - **Quỹ là Tài khoản tiền** (FR-13, quyết định 25/11/2026): bỏ collection `funds` và trường `transactions.fund_id` của tài liệu kỹ thuật. Quỹ là một document `accounts` với `type = fund`, `fund_scope` (`shared` | `private`) và `owner_uid` (với Quỹ riêng). Nạp, rút = Chuyển khoản (`to_account_id`); chi từ Quỹ = Chi có `account_id` là Quỹ. Báo cáo theo Quỹ = báo cáo theo `accounts` có `type = fund`.
- **Trường cần thêm (gợi ý trước kiến trúc; đã chốt trong spine, AD-3, AD-8, AD-23):**
  - `households.plan`: `free` | `premium` | `ai_ultra_plus`, chỉ máy chủ ghi; suy ra từ các Gói đang áp (Hộ hưởng Gói cao nhất, FR-33).
  - Quyền lợi Gói gắn với **người mua**, không gắn với Hộ (FR-33): bản ghi entitlement theo `purchaser_uid` + `applied_household_id` (null = chưa áp). RevenueCat `app_user_id` nên là uid Firebase của người mua, để chuyển Gói giữa các Hộ không phụ thuộc thiết bị.
  - `members`:
    - trạng thái `write_locked` cho Người ghi tạm khoá (FR-34) và lựa chọn của Chủ hộ về Người ghi giữ quyền ghi;
    - `is_child` cho Thành viên trẻ em (FR-47) kèm tham chiếu bằng chứng đồng ý.
  - `accounts` loại Quỹ: `archived` (FR-13; Quỹ riêng của người đã rời Hộ bị xoá hẳn, FR-6, AD-3), `read_only_reason` khi Quỹ chung vượt giới hạn Gói (vẫn cho Chuyển khoản ra).
  - Lời mời đang chờ chiếm chỗ theo Vai trò (FR-4): cần đếm được chỗ đang giữ ở máy chủ.
  - Các thực thể P1 khác cần chỗ lưu (chi tiết trường ở §11): `budgets` (FR-26), kế hoạch Trả góp (FR-53), quy tắc Giao dịch định kỳ (FR-17: mỗi N, hiện đúng ngày hay từ đầu Kỳ), Tiền tệ phụ và tỷ giá hiện hành của Hộ (FR-11), Mẫu giao dịch (FR-16), kho gợi ý ghi chú theo Người dùng (FR-16), cài đặt nhắc ghi sổ theo Người dùng và thiết bị (FR-56), `account_groups` (FR-7), `day_notes` (FR-55).

## 4. Bảo mật, sao lưu và đổi backend

- Security Rules chỉ kiểm tra quyền theo Vai trò, không chứa logic nghiệp vụ. `plan`/`premium_until` và entitlement chỉ Functions ghi. Secret nằm trong Secret Manager. Bật App Check.
- **Giới hạn và quyền lợi Gói (FR-4, FR-13, FR-19, FR-33, FR-34) phải được thực thi ở máy chủ**, không chỉ ở app — cần kiến trúc quyết định cách thực thi mà không đưa nghiệp vụ vào Rules. Hạn mức Lượt AI (FR-40): xem §8.
- **Riêng tư Quỹ riêng (FR-13) phải được thực thi ở máy chủ.**
  - Quy tắc (PRD FR-13): Quỹ riêng là Tài khoản tiền loại Quỹ của một Thành viên. Chỉ chủ Quỹ đọc được tên, Số dư và mọi Thu/Chi có `account_id` là Quỹ đó. Người khác, kể cả Chủ hộ, chỉ đọc được các Chuyển khoản vào/ra Quỹ, với phía Quỹ không tên ("Quỹ riêng"). Chủ Quỹ ghi, sửa, xoá mọi Giao dịch của Quỹ; Thành viên được ghi khác chỉ ghi được Chuyển khoản **vào** Quỹ riêng của người khác (không thấy tên, Số dư) và sửa, xoá Chuyển khoản do chính mình tạo (PRD FR-13, Q15).
  - Lý do phải tách dữ liệu: Security Rules của Firestore chỉ cho phép hoặc chặn đọc cả document, không ẩn được từng trường, nên không thể để tên Quỹ riêng, hay Thu/Chi trong Quỹ riêng, nằm trong document hoặc truy vấn mà mọi Thành viên đọc được.
  - Các bề mặt phải kín:
    - document `accounts` của Quỹ riêng (tên, số dư ban đầu, cài đặt);
    - Thu/Chi có `account_id` là Quỹ riêng — kể cả phí chuyển khoản khi nguồn là Quỹ riêng;
    - `account_id`/`to_account_id` trỏ tới Quỹ riêng trên Chuyển khoản người khác đọc được (chỉ mang ID mờ);
    - Lịch sử sửa (giá trị trước/sau);
    - `monthly_summaries` và mọi bảng tổng hợp theo Kỳ, Danh mục, Tài khoản tiền, Ngân sách, tài sản ròng — vì báo cáo khác nhau theo người xem (kiến trúc không lưu bảng tổng hợp nào ở P1, AD-2);
    - chi tiết Tài khoản tiền theo ngày/tháng/năm (FR-7) và danh sách lần lặp sắp tới (FR-17);
    - quy tắc Giao dịch định kỳ có Quỹ riêng (chỉ thiết bị của chủ Quỹ đọc và sinh) và Mẫu giao dịch dùng Quỹ riêng (FR-16);
    - kho gợi ý ghi chú (FR-16);
    - widget (FR-22);
    - sao chép và sửa hàng loạt (FR-51, FR-52);
    - file xuất Excel/CSV/JSON tạo trên máy và file PDF (FR-27, FR-31), file nhập Excel (FR-57);
    - dữ liệu gửi Trợ lý AI (FR-41);
    - nhắc cục bộ và thông báo đẩy (FR-28, FR-29, FR-56).
  - Vì Excel và CSV được tạo trên máy (§11), dữ liệu kín không bao giờ được tới máy của người khác; ẩn trên giao diện là không đủ.
  - Hướng gợi ý: Quỹ riêng và Thu/Chi trong Quỹ riêng nằm ở đường dẫn/collection chỉ chủ Quỹ đọc được (Chủ hộ cũng không); Chuyển khoản vào/ra Quỹ riêng nằm ở sổ chung nhưng phía Quỹ chỉ mang ID mờ; bảng tổng hợp tính theo từng người xem, hoặc tách phần chung và phần riêng của từng người rồi cộng trên máy. Khi chủ Quỹ rời Hộ, Quỹ riêng bị xoá hẳn (FR-6). Đã chốt: vùng riêng `households/{hid}/private/{membership_id}`, bí danh `pf:` ở sổ chung, báo cáo tính trên máy theo người xem (AD-2, AD-3, AD-4).
- **Sao lưu (NFR-9):** sao lưu Firestore định kỳ, hoặc đẩy sang BigQuery (cũng là đường làm báo cáo nặng, §5). Thời gian giữ bản sao lưu phải khớp thời hạn xoá (PRD Q7). Đã chốt: sao lưu hằng ngày giữ 14 ngày và PITR 7 ngày; dữ liệu đã xoá rời khỏi bản sao lưu trong ≤ 14 ngày (AD-16).
- **Quy trình đổi backend 6 bước:**
  1. Dựng backend mới, viết adapter và contract test.
  2. Phát hành app chứa cả hai adapter, nâng `min_app_version`.
  3. Nạp dữ liệu sang backend mới, giữ nguyên UUID.
  4. Ghi song song vào cả hai, vẫn đọc từ Firestore, đối soát.
  5. Chuyển đọc theo nhóm Hộ 5% → 50% → 100%; cờ `backend_provider` đặt **theo từng Hộ**; nếu lỗi, đổi cờ về `firestore`.
  6. Tắt ghi vào Firestore, giữ lại bản sao lưu.

## 5. Câu hỏi cần chốt trước kiến trúc

- **Vùng đặt dữ liệu (câu hỏi mở PRD Q13) — đã chốt `asia-southeast1` (AD-16):** ứng viên `asia-southeast1` (Singapore) để độ trễ thấp với Người dùng VN. Vùng phải chốt trước khi tạo dự án vì không đổi được sau đó. Vùng quyết định nội dung hồ sơ chuyển dữ liệu ra nước ngoài (CR-6) và ảnh hưởng ngưỡng đồng bộ ≤ 5 giây (NFR-2). Cần kiểm tra: hạn mức miễn phí và giá của vùng đơn có giống vùng đa khu vực không?
- **Kỳ tuỳ chỉnh (FR-23):** `monthly_summaries/{yyyy-mm}` đang tính theo tháng dương lịch, sẽ sai khi Hộ chọn ngày bắt đầu Kỳ khác ngày 1, và phải tính lại khi Hộ đổi ngày bắt đầu (áp ngay cho mọi Kỳ, kể cả Kỳ hiện tại). Bảng tổng hợp cũng phải xử lý được tuần theo ngày đầu tuần của Hộ, Chuyển khoản tính như Chi (FR-50), Carry-over (FR-54), quy đổi tiền tệ theo tỷ giá đã lưu của từng Giao dịch (FR-11) và báo cáo khác nhau theo người xem (FR-13). Đã chốt: không lưu bảng tổng hợp; mọi báo cáo là hàm thuần tính trên máy (AD-2, AD-11), nên đổi ngày bắt đầu Kỳ không cần tính lại dữ liệu đã lưu.
- **Báo cáo trên NoSQL (rủi ro PRD §11):** báo cáo theo Kỳ tuỳ chỉnh, theo Người tạo (FR-24), theo Dòng tách (FR-18), Báo cáo nâng cao (FR-27) khó làm và tốn lượt đọc trên Firestore. Tải mới ở P1: xu hướng nhiều khoảng và Kỳ tuần (FR-23, FR-24), tính lại khi bật/tắt FR-50 và FR-54, quy đổi tiền tệ, xu hướng tài sản ròng (FR-10), chi tiết Tài khoản tiền theo ngày/tháng/năm (FR-7), số phải trả của thẻ (FR-9). Cách giảm theo tài liệu kỹ thuật: tính trên máy, bảng tổng hợp, phân trang; khi lớn thì đẩy sang BigQuery hoặc đổi backend sang Supabase (§1, §4).
- **Dòng tách (FR-18):** lưu `splits[]` trong Giao dịch, và báo cáo tính theo dòng thế nào?
- **Giao dịch định kỳ (FR-17):** nên sinh Giao dịch định kỳ ở đâu để các thiết bị không sinh trùng, mà không đặt nghiệp vụ vào trigger? Một hướng: ID xác định từ quy tắc + ngày.
- **Loại Tài khoản tiền (FR-7, FR-9, FR-10, FR-13, P1):** `cash`, `bank`, `debit_card` (có `linked_account_id`), `ewallet`, `fund`, `credit_card`, `overdraft`, `loan`, `savings`, `investment`, `insurance`, `real_estate`, `receivable` (cho mượn), `payable` (đi mượn); ngày chốt sao kê, ngày thanh toán, Tài khoản tiền thanh toán; Trả góp (FR-53). Các trường thêm ở §11.
- **Quỹ là Tài khoản tiền và riêng tư Quỹ riêng (FR-13):** mô hình `accounts` loại `fund` theo §3; mô hình dữ liệu giữ kín Quỹ riêng theo §4. Chuyển khoản vào/ra Quỹ riêng nằm ở sổ chung, còn Thu/Chi trong Quỹ riêng thì không — cần chốt cách lưu và truy vấn.
- **Ảnh hoá đơn (FR-19):** Cloud Storage, chi phí, giới hạn dung lượng.
- ~~**Định dạng file xuất Money Manager trên Android (FR-30):** cần file mẫu thật.~~ Đã có (06/12/2026): Excel một sheet 12 cột, xem `docs/money-manager-export-format.md`.
- **Gói đi theo người mua (FR-33, FR-34):** mô hình entitlement theo §3; xử lý khi người mua rời Hộ, chuyển Gói, xoá tài khoản; trường hợp Hộ được áp hai Gói.
- **Định dạng file xuất JSON (FR-31, FR-49):** tên trường kỹ thuật cố định, không theo Ngôn ngữ giao diện (chỉ Excel và CSV dùng tên cột theo ngôn ngữ); dùng `schema_version` thế nào để khôi phục được qua các phiên bản?

## 6. Chi phí dự kiến

- Năm đầu khoảng 135 USD nếu lên cả hai store; 35,5 USD nếu chưa lên iOS (theo PRD §9.1, iOS lùi tới P3).
  - Tên miền .com: 10,46 USD/năm.
  - Google Play: 25 USD một lần.
  - Apple Developer: 99 USD/năm.
- Firebase 0 USD trong hạn mức miễn phí. Với 10.000 Người dùng/ngày, mỗi người 200 lượt đọc, chi phí ước tính khoảng 20 USD/tháng.
- **Giả định tính chi phí (theo tài liệu kỹ thuật mục 12):** mỗi Người dùng 50–200 lượt đọc/ngày; khi vượt hạn mức miễn phí, khoảng 0,03 USD/100.000 lượt đọc (kiểm lại theo vùng đã chọn, Q13); phí RevenueCat cho tài khoản cá nhân chưa rõ (PRD Q6); phí Casso/SePay (backlog) dự kiến bù bằng doanh thu Gói trả phí.
- Bật gói Blaze và đặt cảnh báo ngân sách ngay khi tạo project (AD-16).

## 7. Bối cảnh thị trường và pháp lý

Xem [research-landscape.md](research-landscape.md). Các điểm đã dùng trong PRD:
- **Điểm khác biệt:** đối thủ đã có tính năng đọc thông báo, nên OurMoney định vị bằng sổ chung có phân quyền.
- **Giá:** khoảng giá thuê bao app tài chính ở VN.
- **Pháp lý:** NĐ 356 xếp dữ liệu ngân hàng là nhạy cảm; dùng hạ tầng ngoài VN là chuyển dữ liệu ra nước ngoài.
- **Cho backlog F10:** Google Play yêu cầu thông báo rõ trong app trước khi xin quyền đọc thông báo; từ Android 15 thông báo chứa OTP bị ẩn nội dung với app bên thứ ba.

## 8. Trợ lý AI (FR-37…FR-42) — gợi ý cho kiến trúc

- **Gọi AI ở máy chủ, không gọi thẳng từ app:** khoá API không nằm trong app; máy chủ đếm Lượt AI (FR-40) trước khi gọi, nên app bị can thiệp cũng không vượt được hạn mức. Kiến trúc đã chốt: proxy Trợ lý AI là một Command (AD-5), làm ở P3.
- **Mô hình cần có:** hiểu tiếng Việt đời thường, đọc ảnh (hoá đơn), trả kết quả có cấu trúc (JSON theo schema Giao dịch đề xuất). Ứng viên: dòng Claude của Anthropic (Haiku cho tin nhắn để rẻ và nhanh, Sonnet cho ảnh hoá đơn khó) hoặc nhà cung cấp tương đương. Chọn ở bước kiến trúc, dựa trên chi phí mỗi Lượt AI và độ chính xác trên bộ hoá đơn VN thật.
- **Đầu vào gửi cho mô hình (tối thiểu, khớp CR-9):** câu nhắn hoặc ảnh; tên Danh mục; tên các Tài khoản tiền mà người gửi tin được xem (kể cả Quỹ chung và Quỹ riêng của chính họ, không gồm Quỹ riêng của người khác, FR-13); Mẫu giao dịch người đó được xem; ánh xạ học từ thói quen (FR-41); giờ hiện tại theo múi giờ VN. Không gửi lịch sử Giao dịch đầy đủ, số dư hay tên Thành viên.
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

Một người lớn trong gia đình chủ sản phẩm dùng iPhone và ghi sổ qua bản web cho tới khi có app iOS ở P3. Kiến trúc cần thiết kế quanh các giới hạn sau:
- **Lưu trữ offline:** cache offline của Firestore trên web dùng IndexedDB. Nếu Người dùng không mở trang web trong 7 ngày, Safari có thể xoá dữ liệu mà script của trang đã lưu, trừ web app đã thêm vào màn hình chính. Nếu dữ liệu bị xoá khi còn Giao dịch chưa đồng bộ, app vi phạm NFR-1. Vì vậy, luồng làm quen trên iPhone nên hướng dẫn "Thêm vào màn hình chính", và app nên cảnh báo khi còn Giao dịch chưa đồng bộ lâu.
- **Khoá app (FR-2):** PIN chạy trên mọi trình duyệt; sinh trắc học qua WebAuthn chỉ khi trình duyệt hỗ trợ.
- **Thông báo đẩy (FR-28, FR-29, P2):** trên iPhone chỉ nhận được khi web app đã thêm vào màn hình chính (iOS 16.4 trở lên) và Người dùng cho phép.
- **Widget (FR-22):** không có trên bản web.
- **Nhắc ghi sổ hằng ngày (FR-56, P1) — PRD đưa vào P1, phần bản web còn là `[ASSUMPTION]`:** bản web có nhắc từ P1, ở mức cố gắng. Trình duyệt không hẹn giờ thông báo cục bộ được khi trang đã đóng, nên trên bản web nhắc đi qua Web Push từ máy chủ, hẹn theo giờ từng Người dùng chọn: cần mạng lúc đến giờ, cần quyền thông báo, và trên iPhone chỉ nhận được khi web app đã thêm vào màn hình chính (iOS 16.4 trở lên). Kiến trúc đã chốt: Command chạy theo lịch `sendDueReminders` đọc cài đặt nhắc và gửi Web Push (AD-5, AD-18); tần suất chốt ở story FR-56. Trên Android, nhắc là thông báo cục bộ, không cần máy chủ.
- **Ghi nhanh (FR-16):** bố cục một cột, nút ghi trong tầm ngón cái, bàn phím số mở sẵn ở ô số tiền.

## 11. Đối chiếu Money Manager (2026-11-25)

Nguồn: [gap-money-manager.md](../../ux-designs/ux-our-money-management-2026-11-24/.working/gap-money-manager.md), lấy từ [mô tả trên Google Play](https://play.google.com/store/apps/details?id=com.realbyteapps.moneymanagerfree) và [Android User Guide của Realbyte](https://help.realbyteapps.com/hc/en-us/categories/360003093993-Android-User-Guide).

**Phiên bản tham chiếu:** Money Manager Android 4.13.3. Thứ tự ưu tiên giữa PRD và Money Manager theo quy tắc Money Manager ở PRD §0; các khác biệt có chủ đích và danh sách "Không chép" dưới đây là điều PRD đã ghi rõ. Quỹ của OurMoney nay là một loại Tài khoản tiền nên hành xử như mọi Tài khoản tiền của Money Manager; chỉ phần riêng tư của Quỹ riêng là riêng của OurMoney.

**Hành vi chép từ Money Manager (đều P1):**
- Tài khoản tiền: nhóm, sắp thứ tự, "Tính vào tổng", xoá và khôi phục, xem theo ngày/tháng/năm, thẻ ghi nợ gắn tài khoản liên kết (FR-7); thẻ tín dụng có Tài khoản tiền thanh toán, ngày chốt sao kê, ngày thanh toán, dư nợ và số phải trả, nút Trả = Chuyển khoản nội bộ (FR-9); tiết kiệm, đầu tư, bảo hiểm, khoản vay, thấu chi, bất động sản, biểu đồ tài sản (FR-10); Chuyển khoản tính như Chi (FR-50); Tiền tệ phụ, tỷ giá sửa theo từng Giao dịch, cập nhật mọi tỷ giá một lần, Chuyển khoản khác tiền tệ (số tiền nguồn, tỷ giá, số tiền đích; phí theo tiền tệ nguồn), tổng bằng Tiền chính theo tỷ giá đã lưu của từng Giao dịch (FR-11).
- Ghi: số tiền âm cho hoàn tiền, Chuyển khoản không Danh mục, có phí, đổi chiều nguồn ⇄ đích (FR-14); sao chép (FR-51); sửa hàng loạt (FR-52); tự hoàn thành ghi chú (FR-16); lặp mỗi N, hiện đúng ngày hay từ đầu Kỳ, danh sách sắp tới (FR-17); Trả góp trên thẻ — cả khoản là Chi ngày mua, chỉ theo dõi x/n và số còn lại (FR-53); nhiều ảnh mỗi Giao dịch (FR-19).
- Xem và báo cáo: cách xem Ngày, Lịch, Tuần, Tháng, Tổng kết, màn mở đầu, màu Thu/Chi (FR-25); Carry-over (FR-54); Ghi chú theo ngày (FR-55); xu hướng nhiều khoảng, Kỳ tuần/tháng/năm/tuỳ chọn, xem xu hướng của một Danh mục (FR-24); chọn ngày đầu tuần (FR-23); Ngân sách theo Danh mục (FR-26); bật/tắt Danh mục con (FR-12).
- Khác: nhắc ghi sổ hằng ngày (FR-56); xuất Excel cùng định dạng với file mẫu nhập (FR-31, FR-57); nhập Excel theo mẫu (FR-57); widget ghi nhanh Android (FR-22).

**Khác Money Manager có chủ đích:**
- Bật/tắt Danh mục con (FR-12) và ngày đầu tuần (FR-23) là cài đặt của Hộ, không phải của app trên từng máy, để mọi Thành viên ghi và xem cùng một cách.
- Số chữ số thập phân theo chuẩn của tiền tệ, Người dùng không tự chọn (FR-11, `[ASSUMPTION]` trong PRD).

**Không chép (đã có cách khác):** sao lưu Google Drive/trên máy (thay bằng NFR-9, FR-31, FR-49); PC Manager qua Wi-Fi (thay bằng bản web FR-21); chuyển dữ liệu sang máy mới (đăng nhập là có); nhập bằng bàn phím ngoài và màn hình ngang trên tablet (thay bằng bản web trên máy tính, FR-21); xem file Excel trong app (mở file xuất bằng app bảng tính trên máy).

**Ghi chú kỹ thuật (gợi ý; chốt ở bước kiến trúc):**
- `accounts`: thêm `type` (danh sách ở §5, gồm `fund`), `currency`, `group_id`, `sort_order`, `include_in_totals`, `transfer_as_expense`, `deleted_at` (khôi phục được); với Quỹ: `fund_scope`, `owner_uid` (§3); với thẻ tín dụng: `billing_account_id`, `statement_day`, `payment_day`; với thẻ ghi nợ: `linked_account_id`. Cần bảng `account_groups`.
- Xoá Tài khoản tiền (FR-7): Chuyển khoản có một phía là Tài khoản tiền đã xoá vẫn phải tính vào Số dư của phía còn dùng; Thu/Chi của Tài khoản tiền đã xoá bị loại khỏi sổ và báo cáo.
- `transactions`: `amount` có dấu (cho số tiền âm); với Chuyển khoản khác tiền tệ, `amount` theo tiền tệ nguồn, thêm `exchange_rate` và `to_amount` theo tiền tệ đích (FR-11); `exchange_rate` lưu theo Giao dịch và mọi tổng bằng Tiền chính dùng tỷ giá này; `fee_amount` (tiền tệ nguồn) và liên kết tới khoản Chi cho phí, sinh kèm Chuyển khoản; liên kết tới kế hoạch Trả góp; nhiều ảnh (`attachments[]`). Không có `fund_id`; Chuyển khoản không có `category_id`.
- Trả góp (FR-53): **không sinh Giao dịch cho từng phần**. Khoản Chi gốc được ghi đủ số tiền vào ngày mua; một bản ghi kế hoạch Trả góp (`installment_plans`: `transaction_id`, `card_account_id`, `n`, `start_cycle`, số tiền mỗi phần, trạng thái tất toán sớm) dùng để tính số phải trả mỗi chu kỳ sao kê (FR-9) và hiện x/n, số còn lại.
- `budgets` (FR-26): theo Danh mục và Kỳ, số tiền bằng Tiền chính. Quy tắc Giao dịch định kỳ (FR-17): `interval_unit`, `interval_n`, `display_mode` (`on_date` | `from_period_start`), các lần bỏ qua/sửa riêng; với Quỹ riêng thì chỉ chủ Quỹ đọc (§4). Tiền tệ phụ của Hộ và tỷ giá hiện hành (FR-11). Mẫu giao dịch (FR-16). Kho gợi ý ghi chú theo Người dùng (FR-16).
- Chuyển khoản tính như Chi (FR-50) và Carry-over (FR-54) là phép tính khi làm báo cáo, không ghi thêm Giao dịch; báo cáo tính trên máy nên bật/tắt các cài đặt này có hiệu lực ngay (không có bảng tổng hợp, AD-2).
- Ghi chú theo ngày (FR-55): collection riêng `day_notes` (ngày, nội dung, màu, Người tạo), đồng bộ offline như Giao dịch.
- Nhắc ghi sổ (FR-56): thông báo cục bộ hẹn giờ trên Android (không cần máy chủ, chạy cả khi mất mạng); bản web qua Web Push từ máy chủ, ở mức cố gắng (§10). Cài đặt nhắc lưu theo Người dùng và thiết bị (máy chủ cần đọc được cài đặt của thiết bị web).
- Excel (FR-31, FR-57): xuất và đọc `.xlsx` trên máy, không qua máy chủ; file xuất và file mẫu dùng cùng bộ cột để nhập lại được; có bản tiếng Việt và tiếng Anh (tên cột theo Ngôn ngữ giao diện), có cột `schema_version` hoặc ô phiên bản để nhận diện mẫu cũ. File JSON dùng tên trường kỹ thuật cố định (§5).
- Nhập từ Money Manager (FR-30): theo file xuất thật (06/12/2026), mỗi Chuyển khoản là một dòng `Transfer-Out` (không cần ghép); file không có phí, số âm, dấu Trả góp hay thông tin Tài khoản tiền (loại, nhóm, số dư ban đầu); cài đặt thẻ, Tính vào tổng, Chuyển khoản tính như Chi, kế hoạch Trả góp, Giao dịch định kỳ, Ngân sách, Ghi chú theo ngày không có trong file nên phải khai lại.
- Cài đặt mới của Hộ: ngày đầu tuần (FR-23), Carry-over (FR-54), bật/tắt Danh mục con (FR-12), Tiền tệ phụ và tỷ giá (FR-11). Số chữ số thập phân là thuộc tính của tiền tệ (ISO 4217), không phải cài đặt. Cài đặt theo Người dùng: màn mở đầu, màu Thu/Chi (FR-25), kho gợi ý ghi chú (FR-16).
