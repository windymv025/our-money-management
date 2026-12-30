# Ứng dụng quản lý chi tiêu gia đình — Tài liệu kỹ thuật tổng quan

Nov 24, 2026 · @Vuong PHAM Minh

> **Cập nhật 26/11/2026:** kiến trúc chính thức nằm ở [ARCHITECTURE-SPINE.md](../_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md) (AD-1…AD-25) và PRD. Khi tài liệu này khác spine hoặc PRD, theo spine và PRD. Các chỗ đã đổi được ghi "(spine AD-n)" ngay tại chỗ; mô hình dữ liệu ở mục 8 chỉ còn giá trị lịch sử.

Tài liệu chốt kiến trúc giai đoạn 1: app quản lý chi tiêu cho gia đình, xây bằng Flutter + Firebase + Cloudflare, kiếm tiền bằng quảng cáo và gói Premium, và viết theo hướng đổi được backend về sau mà người dùng không bị ảnh hưởng.

## 1. Bối cảnh và nhu cầu người dùng

Gia đình đang dùng [Money Manager (Realbyte)](https://play.google.com/store/apps/details?id=com.realbyteapps.moneymanagerfree) và gặp các vấn đề sau:

| Vấn đề hiện tại | Hệ quả | Nhu cầu |
| --- | --- | --- |
| Mỗi người ghi trên máy riêng, không đồng bộ | Quỹ chung phải ghi 2 lần trên 2 thiết bị | Một sổ chung cho cả hộ, đồng bộ tức thì giữa các thành viên |
| Không có khái niệm hộ gia đình | Sau này không thêm được con | Mời thành viên vào hộ, phân quyền (chủ hộ, người ghi, người chỉ xem) |
| Giao dịch rải ở nhiều tài khoản ngân hàng, ví MoMo, ZaloPay | Ghi chép tốn công, dễ sót, khó đối chiếu chuyển khoản nội bộ | Quản lý nhiều tài khoản, chuyển khoản nội bộ là 1 bản ghi; về sau tự lấy giao dịch |
| Chỉ dùng tốt trên điện thoại | Đối chiếu nhiều tài khoản trên màn hình nhỏ rất bất tiện | Bản web dùng trên máy tính |
| Có quảng cáo | Trải nghiệm kém | Bản miễn phí có quảng cáo vừa phải, có gói trả phí để bỏ |

Ngoài nhu cầu của gia đình, sản phẩm hướng tới thương mại hoá. Vì vậy cần chi phí vận hành thấp, lưu trữ linh hoạt và bảo mật dữ liệu tài chính đúng luật.

## 2. Mục tiêu và phạm vi

Giai đoạn 1 ưu tiên ra mắt nhanh để thử thị trường, với chi phí gần như bằng 0, nhưng không đánh đổi khả năng chuyển nền tảng về sau.

**Mục tiêu**

- Gia đình tác giả bỏ hẳn app cũ, ghi chép chung trên một sổ duy nhất.
- Có bản Android, iOS và web từ cùng một bộ code.
- Có nguồn thu từ quảng cáo (AdMob) và gói Premium theo hộ gia đình.
- Backend thay được (Supabase, Cloudflare hoặc tự host) mà người dùng không phải đăng nhập lại hay mất dữ liệu.

**Trong phạm vi giai đoạn 1**

- Đăng nhập, hộ gia đình, mời thành viên và phân quyền.
- Tài khoản, quỹ, danh mục, giao dịch thu, chi, chuyển khoản nội bộ.
- Báo cáo cơ bản, xuất dữ liệu.
- Đọc thông báo biến động số dư trên Android (ngân hàng, MoMo, ZaloPay) để gợi ý giao dịch.
- Quảng cáo và gói Premium.

**Ngoài phạm vi giai đoạn 1**

- Đồng bộ trực tiếp với ngân hàng qua Casso/SePay (để dành cho Premium ở giai đoạn ra mắt).
- Mã hoá đầu-cuối, bản desktop native, tính năng AI phân loại giao dịch.

## 3. Yêu cầu chức năng

Mức ưu tiên: P1 = bản MVP cho gia đình, P2 = bản beta công khai, P3 = ra mắt thương mại.

| Mã | Chức năng | Mô tả | Ưu tiên | Gói |
| --- | --- | --- | --- | --- |
| F01 | Đăng nhập | Google, email; trên iOS thêm Sign in with Apple | P1 | Miễn phí |
| F02 | Hộ gia đình | Tạo hộ, mời thành viên bằng link/mã, vai trò owner/editor/viewer | P1 | Miễn phí |
| F03 | Tài khoản | Tiền mặt, ngân hàng, ví điện tử, thẻ tín dụng; số dư đầu kỳ | P1 | Miễn phí |
| F04 | Quỹ | Quỹ chung và tài khoản riêng, giới hạn số quỹ ở bản miễn phí | P1 | Miễn phí / Premium |
| F05 | Giao dịch | Thu, chi, chuyển khoản nội bộ (1 bản ghi), danh mục, ghi chú, người ghi | P1 | Miễn phí |
| F06 | Đồng bộ | Ghi offline, tự đồng bộ khi có mạng, thành viên khác thấy ngay | P1 | Miễn phí |
| F07 | Báo cáo cơ bản | Thu chi theo tháng, theo danh mục, theo quỹ | P1 | Miễn phí |
| F08 | Xuất dữ liệu | CSV/JSON toàn bộ dữ liệu của hộ | P1 | Miễn phí |
| F09 | Bản web | Cùng code Flutter, cài được như PWA | P1 | Miễn phí |
| F10 | Đọc thông báo | Android: bắt thông báo biến động số dư, đưa vào hàng chờ xác nhận | P2 | Miễn phí |
| F11 | Quảng cáo | AdMob không cá nhân hoá, chỉ với bản miễn phí | P2 | Miễn phí |
| F12 | Premium | Mua trong app qua Google Play / App Store, áp dụng cho cả hộ | P3 | Premium |
| F13 | Đồng bộ ngân hàng | Webhook Casso/SePay tạo giao dịch chờ xác nhận | P3 | Premium |
| F14 | Báo cáo nâng cao | Xu hướng, ngân sách nâng cao, so sánh kỳ, xuất PDF/Excel (ngân sách cơ bản xem F24) | P3 | Premium |
| F15 | Nhập dữ liệu từ app cũ | Nhập file xuất Excel/CSV của Money Manager (Realbyte): tài khoản, danh mục, giao dịch; xem trước và báo dòng lỗi trước khi ghi | P1 | Miễn phí |
| F16 | Giao dịch định kỳ | Thu, chi, chuyển khoản lặp theo ngày/tuần/tháng/năm (tiền nhà, điện, internet, học phí); sửa hoặc bỏ một lần mà không đổi cả chuỗi | P1 | Miễn phí |
| F17 | Nhập nhanh | Mẫu giao dịch cho các khoản hay lặp; máy tính ngay trong ô nhập số tiền | P1 | Miễn phí |
| F18 | Khoá app | Mã PIN hoặc vân tay/Face ID; hỏi lại sau khoảng thời gian tuỳ chỉnh | P1 | Miễn phí |
| F19 | Tìm kiếm và hiển thị | Tìm, lọc theo tài khoản/danh mục/quỹ/người ghi/khoảng thời gian; tag; xem dạng lịch; giao diện sáng/tối | P1 | Miễn phí |
| F20 | Ngày bắt đầu tháng | Hộ chọn ngày bắt đầu kỳ (ví dụ ngày nhận lương); báo cáo và ngân sách tính theo kỳ này | P1 | Miễn phí |
| F21 | Tách giao dịch | Một hoá đơn chia thành nhiều dòng, mỗi dòng một danh mục/quỹ | P2 | Miễn phí |
| F22 | Thẻ tín dụng | Ngày sao kê, hạn thanh toán, dư nợ, số phải trả kỳ này; trả góp | P2 | Miễn phí |
| F23 | Vay nợ và tài sản | Khoản vay, tiết kiệm, cho mượn/đi mượn; biểu đồ tài sản ròng theo thời gian | P2 | Miễn phí |
| F24 | Ngân sách cơ bản | Ngân sách theo danh mục theo kỳ, biểu đồ ngân sách so với thực chi | P2 | Miễn phí |
| F25 | Ảnh hoá đơn | Đính kèm ảnh vào giao dịch; giới hạn dung lượng ở bản miễn phí | P2 | Miễn phí / Premium |
| F26 | Widget | Widget nhập nhanh và tổng thu chi trên màn hình chính (Android, iOS) | P2 | Miễn phí |
| F27 | Đa tiền tệ | Tài khoản và giao dịch bằng ngoại tệ, quy đổi về tiền chính của hộ | P3 | Premium |

Mọi giao dịch đến từ nguồn tự động (F10, F13) đều vào hàng chờ để người dùng xác nhận và gán quỹ, không ghi thẳng vào sổ.

F15–F27 bổ sung sau khi đối chiếu với Money Manager (Realbyte), xem mục 15.

## 4. Yêu cầu phi chức năng

| Nhóm | Yêu cầu |
| --- | --- |
| Offline | Ghi, sửa, xem được khi mất mạng; tự đồng bộ khi có mạng lại |
| Đồng bộ | Thay đổi của một thành viên hiện trên máy thành viên khác trong vài giây khi cả hai online |
| Đa nền tảng | Android, iOS, web (PWA) từ một bộ code |
| Chi phí | 0 USD vận hành ở giai đoạn gia đình; chi phí tăng theo số người dùng, có cảnh báo ngân sách |
| Mở rộng | Phục vụ hàng nghìn hộ mà không phải sửa kiến trúc |
| Bảo mật | Mã hoá khi truyền và khi lưu; mỗi hộ chỉ đọc được dữ liệu của mình; không lưu mật khẩu ngân hàng |
| Pháp lý | Tuân thủ Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 và Nghị định 356/2025/NĐ-CP |
| Khả năng chuyển đổi | Đổi backend không bắt người dùng đăng nhập lại, không mất dữ liệu, có thể quay lại ngay khi lỗi |
| Quan sát | Ghi nhận lỗi (Crashlytics), số liệu sử dụng (Analytics), cảnh báo chi phí |

## 5. Quyết định công nghệ

Chọn Flutter + Firebase + Cloudflare vì bộ này ra sản phẩm nhanh nhất, có sẵn đồng bộ offline, và quảng cáo cùng hệ sinh thái Google.

| Thành phần | Lựa chọn | Lý do |
| --- | --- | --- |
| App (Android, iOS, web) | Flutter, Dart 3, Riverpod | Một bộ code cho mọi nền tảng; FlutterFire và plugin AdMob do Google duy trì; đã có 1 năm kinh nghiệm Flutter |
| Đăng nhập | Firebase Auth | Miễn phí tới 50.000 người dùng/tháng; JWT được Supabase và Cloudflare chấp nhận khi đổi backend |
| Cơ sở dữ liệu | Cloud Firestore | Có sẵn offline và realtime; [gói miễn phí](https://cloud.google.com/firestore/pricing) 1 GiB, 50.000 lượt đọc và 20.000 lượt ghi mỗi ngày |
| Xử lý phía server | Cloud Functions (TypeScript) | Theo mẫu Command: tạo Hộ, Lời mời, đổi Vai trò, rời/xoá Thành viên, chuyển quyền Chủ hộ, xoá Hộ, xoá tài khoản, ghi đồng ý, nhắc ghi sổ cho bản web; từ P3 thêm webhook RevenueCat và proxy Trợ lý AI. Không trigger nào chứa nghiệp vụ (spine AD-5). Gói Blaze ngay khi tạo project |
| Cấu hình từ xa | Remote Config | Bật tắt tính năng, tần suất quảng cáo, cờ chọn backend, phiên bản app tối thiểu |
| Theo dõi | Crashlytics, Analytics, FCM | Miễn phí |
| Quảng cáo | AdMob | Chỉ trên app mobile |
| Thanh toán Premium | Google Play Billing, App Store IAP (qua RevenueCat) | Bắt buộc với nội dung số bán trong app; RevenueCat gộp hai nền tảng |
| Tên miền, DNS | Cloudflare Registrar | Bán đúng giá gốc, gia hạn không tăng giá |
| Host web | Cloudflare Workers Static Assets | Host bản web và website công khai; thay Cloudflare Pages (spine AD-18) |
| Email theo tên miền | Cloudflare Email Routing | Chuyển thư về Gmail, miễn phí |

**Các phương án đã cân nhắc**

| Phương án | Điểm mạnh | Lý do chưa chọn |
| --- | --- | --- |
| Supabase (+ PowerSync) | Postgres, báo cáo SQL mạnh, RLS, ít bị khoá vào nhà cung cấp | Gói miễn phí [bị tạm dừng sau 7 ngày ít hoạt động](https://supabase.com/docs/guides/platform/free-project-pausing), không backup; phải ghép thêm dịch vụ sync. Là đích đến ưu tiên nếu sau này cần báo cáo mạnh |
| Supabase Auth + Turso | SQLite đồng bộ offline, mỗi hộ một database | Hai nhà cung cấp; Turso vừa được [Supabase mua lại](https://supabase.com/blog/supabase-is-acquiring-turso) nên lộ trình có thể thay đổi |
| Cloudflare Workers + Durable Objects | Rẻ nhất khi đông người dùng, không bị ngủ, realtime | Phải tự viết đồng bộ và xử lý xung đột; phải ghép dịch vụ đăng nhập |

## 6. Kiến trúc tổng thể

[embedded content: kiến trúc giai đoạn 1 · Firebase, Cloudflare, dịch vụ ngoài]

App và bản web đọc ghi thẳng Firestore nhờ cache offline, nên mất mạng vẫn dùng được. Cloud Functions chạy các Command (thao tác vượt ranh giới tin cậy: Thành viên, xoá dữ liệu, đồng ý, nhắc ghi sổ cho bản web) và, từ P3, nhận webhook từ cửa hàng ứng dụng (spine AD-5). Cloudflare lo tên miền, host trang giới thiệu và bản web, và email.

## 7. Kiến trúc mã nguồn Flutter

> Khi lệch nhau, theo [ARCHITECTURE-SPINE](../_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md). Cây thư mục chính xác ở mục Structural Seed và AD-1 của spine.

Quy tắc gốc: chỉ lớp `data/` và `services/impl/` được import SDK của Firebase, AdMob, RevenueCat. Đổi nhà cung cấp là viết adapter mới, không sửa màn hình hay nghiệp vụ.

```
lib/
  presentation/        # màn hình, widget, state (Riverpod) — chỉ gọi use case
  domain/
    entities/          # Household, Member, Account, Fund, Category, Transaction
    usecases/          # AddTransaction, TransferBetweenAccounts, InviteMember, ...
    repositories/      # interface: TransactionRepository, HouseholdRepository, ...
  data/
    firestore/         # adapter Firestore + mapper DTO <-> entity
    supabase/          # (sau này) adapter Supabase
    memory/            # adapter in-memory cho test
  services/
    auth_service.dart, ads_service.dart, billing_service.dart,
    analytics_service.dart, feature_flags.dart, notification_reader.dart
    impl/              # FirebaseAuthService, AdMobAdsService, RevenueCatBillingService, ...
  app/                 # khởi tạo, DI (chọn adapter theo feature flag), routing
```

| Interface | Trách nhiệm | Cài đặt giai đoạn 1 |
| --- | --- | --- |
| `TransactionRepository`, `AccountRepository`, `FundRepository`, `HouseholdRepository` | Đọc, ghi, theo dõi thay đổi (stream) dữ liệu của hộ | Firestore |
| `AuthService` | Đăng nhập, lấy ID token, đăng xuất | Firebase Auth |
| `AdsService` | Hiện banner/interstitial; tự tắt khi `isPremium` | AdMob |
| `BillingService` | Danh sách gói, mua, khôi phục, cung cấp `isPremium` của hộ | RevenueCat |
| `AnalyticsService` | Ghi sự kiện, không chứa số tiền hay ghi chú | Firebase Analytics |
| `FeatureFlags` | `backend_provider`, `min_app_version`, tần suất quảng cáo | Remote Config |
| `NotificationReader` | Nhận thông báo biến động số dư, parse thành giao dịch nháp | Plugin Android |

**Quy ước code**

- Không gọi Firebase SDK trong widget.
- Dùng sealed class cho loại giao dịch và trạng thái đồng bộ để `switch` bắt đủ trường hợp.
- Test nghiệp vụ chạy trên adapter in-memory; một bộ test hợp đồng (contract test) dùng chung cho mọi adapter repository.

## 8. Mô hình dữ liệu và quy ước

> Khi lệch nhau, theo [ARCHITECTURE-SPINE](../_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md) (đường dẫn Firestore ở Structural Seed; AD-7 đến AD-12).

Dữ liệu được gom theo hộ và thiết kế như bảng SQL, để chuyển sang Postgres hoặc SQLite chỉ là việc chép dữ liệu.

| Collection (Firestore) | Trường chính |
| --- | --- |
| `users/{uid}` | display\_name, email, default\_household\_id |
| `households/{hid}` | name, owner\_uid, plan (free/premium), premium\_until |
| `households/{hid}/members/{uid}` | role (owner/editor/viewer), joined\_at |
| `households/{hid}/accounts/{id}` | name, type (cash/bank/ewallet/credit), currency, opening\_balance |
| ~~`households/{hid}/funds/{id}`~~ | Đã bỏ: Quỹ là Tài khoản tiền loại Quỹ; Tài khoản riêng nằm ở `households/{hid}/private/{membership_id}/…` (PRD FR-13, spine AD-3) |
| `households/{hid}/categories/{id}` | name, kind (income/expense), parent\_id |
| `households/{hid}/transactions/{id}` | kind (income/expense/transfer), amount, account\_id, to\_account\_id, category\_id, occurred\_on, occurred\_at, note, source (manual/notification/bank), created\_by |
| `households/{hid}/inbox/{id}` | Giao dịch nháp từ thông báo hoặc ngân hàng, chờ xác nhận |
| ~~`households/{hid}/monthly_summaries/{yyyy-mm}`~~ | Đã bỏ: không lưu bảng tổng hợp ở P1, báo cáo tính trên máy (spine AD-2) |

**Quy ước bắt buộc cho mọi bản ghi**

- `id`: UUID v7 do app sinh, không dùng ID tự động của Firestore.
- `amount`: số nguyên có dấu theo đơn vị nhỏ nhất của tiền tệ, kèm mã ISO 4217; không dùng `double` (spine AD-10). Số dư tính từ giao dịch, không lưu cứng.
- Ngày: `occurred_on` (`YYYY-MM-DD`) là nguồn sự thật của ngày lịch; `occurred_at` (UTC) chỉ để sắp xếp (spine AD-9).
- `created_at`, `edited_at`, `server_updated_at`, `deleted_at` (xoá mềm), `schema_version`; không dùng `updated_at` (spine AD-12).
- Liên kết bằng ID dạng chuỗi, không dùng document reference.
- Chuyển khoản nội bộ là một bản ghi `kind = transfer` có cả `account_id` và `to_account_id`.

## 9. Bảo mật, phân quyền và pháp lý

Mỗi hộ là một vùng dữ liệu khép kín: chỉ thành viên có bản ghi trong `members` mới đọc được, và quyền ghi tuỳ vai trò.

| Vai trò | Đọc | Ghi giao dịch | Quản lý tài khoản, quỹ | Mời, xoá thành viên | Mua Premium |
| --- | --- | --- | --- | --- | --- |
| owner | Có | Có | Có | Có | Có |
| editor | Có | Có | Không | Không | Có |
| viewer (ví dụ con) | Có | Không | Không | Không | Không |

**Nguyên tắc kỹ thuật**

- Firestore Security Rules chỉ kiểm tra quyền theo vai trò, không chứa logic nghiệp vụ.
- Trường `plan`, `premium_until` chỉ Cloud Functions được ghi.
- Không lưu mật khẩu ngân hàng. Token Casso/SePay và khoá bí mật chỉ nằm trong Secret Manager của Functions.
- Analytics không gửi số tiền, ghi chú hay tên tài khoản.
- App Check bật cho Firestore và Functions để chặn request không đến từ app thật.

**Tuân thủ pháp lý**

[Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15](https://thuvienphapluat.vn/van-ban/Cong-nghe-thong-tin/Luat-Bao-ve-du-lieu-ca-nhan-2025-91-2025-QH15-625628.aspx) có hiệu lực từ 01/01/2026, kèm [Nghị định 356/2025/NĐ-CP](https://www.ey.com/vi_vn/technical/tax/tax-and-law-updates/nghi-dinh-so-356-2025-nd-cp-quy-dinh-chi-tiet-mot-so-dieu-va-bien-phap-thi-hanh-luat-bao-ve-du-lieu-ca-nhan) thay Nghị định 13. Dữ liệu tài chính nhiều khả năng thuộc nhóm nhạy cảm.

- [ ] Màn hình đồng ý xử lý dữ liệu khi đăng ký, rút lại được
- [ ] Chính sách bảo mật công khai trên trang web (cũng bắt buộc với Google Play, App Store, AdMob)
- [ ] Chức năng xuất và xoá toàn bộ dữ liệu của người dùng hoặc cả hộ
- [ ] Quảng cáo không cá nhân hoá; không chia sẻ dữ liệu chi tiêu cho mạng quảng cáo
- [ ] Ghi nhật ký thao tác quản trị và có quy trình xử lý khi lộ lọt dữ liệu

## 10. Mô hình kiếm tiền

Hai nguồn thu: quảng cáo ở bản miễn phí và gói Premium tính theo hộ, một người mua là cả nhà dùng.

|  | Miễn phí | Premium (theo hộ) |
| --- | --- | --- |
| Ghi chép chung, đồng bộ, bản web | Có | Có |
| Số quỹ | Giới hạn | Không giới hạn |
| Quảng cáo | Có (app mobile) | Không |
| Đọc thông báo trên Android | Có | Có |
| Đồng bộ ngân hàng (Casso/SePay) | Không | Có |
| Báo cáo nâng cao, ngân sách, xuất PDF/Excel | Không | Có |

**Quảng cáo**

- AdMob, loại không cá nhân hoá, không đặt chắn luồng ghi giao dịch.
- Vị trí và tần suất chỉnh bằng Remote Config, không cần phát hành lại app.
- File `app-ads.txt` đặt ở gốc tên miền, trùng với developer website trên store.
- Bản web giai đoạn 1 không có quảng cáo.

**Premium**

1. App gọi `BillingService.purchase()`; giao dịch đi qua Google Play hoặc App Store.
2. RevenueCat xác minh biên lai và gửi webhook tới Cloud Function.
3. Function ghi `plan = premium` và `premium_until` vào hộ của người mua.
4. Mọi máy trong hộ nhận thay đổi qua Firestore; `AdsService` tự tắt quảng cáo.

Quyền Premium luôn do server quyết định; app chỉ đọc. Giá gói và chu kỳ (tháng, năm) chưa chốt.

## 11. Chiến lược chuyển đổi nền tảng

Khi cần rời Firestore, người dùng giữ nguyên tài khoản và dữ liệu, còn việc chuyển diễn ra dần theo từng nhóm hộ và quay lại được bằng một cờ cấu hình.

**Những thứ phải có từ bản đầu**

- Lớp repository và service như mục 7; quy ước dữ liệu như mục 8.
- Remote Config: `backend_provider` (theo hộ) và `min_app_version` (bắt buộc cập nhật).
- Firebase Auth giữ nguyên làm nguồn đăng nhập. Supabase [tin tưởng JWT của Firebase Auth](https://supabase.com/docs/guides/auth/third-party/overview); Cloudflare Workers cũng xác thực được JWT này.
- Xuất dữ liệu định kỳ (backup Firestore hoặc đẩy sang BigQuery) và chức năng xuất cho người dùng.

**Quy trình chuyển**

1. Chuẩn bị: dựng backend mới, viết adapter mới, chạy bộ contract test chung.
2. Phát hành app có sẵn cả hai adapter; nâng `min_app_version` để mọi máy đều có code mới.
3. Nạp dữ liệu cũ sang backend mới (ID UUID giữ nguyên).
4. Ghi song song vào cả hai, vẫn đọc từ Firestore; script đối soát và sửa chỗ lệch.
5. Chuyển đọc theo nhóm hộ: 5%, 50%, 100%. Lỗi thì đổi cờ về `firestore`.
6. Tắt ghi vào Firestore, giữ bản backup thêm một thời gian.

**Không được làm** vì sẽ khoá chặt vào Firebase: logic nghiệp vụ trong Security Rules hoặc trigger; document reference làm khoá liên kết; gọi Firestore SDK trong widget.

## 12. Chi phí dự kiến

Năm đầu khoảng 135 USD nếu lên cả hai store (35,5 USD nếu chưa lên iOS); hạ tầng gần như 0 USD cho tới khi có khoảng 1.000 người dùng mỗi ngày.

| Khoản | Giá | Chu kỳ | Nguồn |
| --- | --- | --- | --- |
| Tên miền .com (Cloudflare Registrar) | 10,46 USD | Năm, gia hạn cùng giá | [whtop](https://www.whtop.com/plans/cloudflare.com/135912) |
| Google Play Console | 25 USD | Một lần | [Google Play Help](https://support.google.com/googleplay/android-developer/answer/6112435) |
| Apple Developer Program | 99 USD | Năm | [tổng hợp 2026](https://magora-systems.com/google-play-developer-account-cost/) |
| Firebase (Blaze ngay khi tạo project, spine AD-16) | 0 USD trong hạn mức miễn phí; Firestore khoảng 0,03 USD / 100.000 lượt đọc khi vượt | Theo mức dùng | [Firestore pricing](https://cloud.google.com/firestore/pricing) |
| Cloudflare Workers Static Assets, DNS, Email Routing | 0 USD |  | [Workers Static Assets](https://developers.cloudflare.com/workers/static-assets/) |
| RevenueCat | Chưa kiểm tra mức phí hiện tại |  |  |
| Casso/SePay (đồng bộ ngân hàng) | Chưa kiểm tra, bù bằng doanh thu Premium | Tháng |  |

Ước tính Firestore: mỗi người dùng khoảng 50 đến 200 lượt đọc mỗi ngày nhờ cache offline. 10.000 người dùng mỗi ngày với 200 lượt đọc tốn khoảng 20 USD/tháng. Đặt cảnh báo ngân sách ngay khi tạo project.

## 13. Lộ trình triển khai

[embedded content: lộ trình · 3 giai đoạn, cổng qua giai đoạn]

Chưa gắn ngày cụ thể: mỗi giai đoạn kết thúc khi đạt cổng của nó. Tài khoản Google Play cá nhân mới có thể phải qua bước thử nghiệm kín trước khi phát hành công khai, nên cần rủ người thử từ sớm.

## 14. Rủi ro và câu hỏi mở

| Rủi ro | Ảnh hưởng | Cách giảm |
| --- | --- | --- |
| Chi phí Firestore tăng theo lượt đọc | Hóa đơn tăng nhanh khi query kém | Delta listener theo `server_updated_at`, cache offline, cảnh báo ngân sách (spine AD-21) |
| Khoá vào Firebase | Chuyển đi tốn công | Repository, quy ước dữ liệu, quy trình mục 11 |
| Firestore là NoSQL | Báo cáo phức tạp khó làm | Tính trên máy bằng hàm thuần; adapter SQLite hoặc BigQuery khi vượt NFR-5 (spine AD-2) |
| Xung đột khi hai người sửa cùng giao dịch offline | Mất chỉnh sửa | Bản sửa có giờ sửa trên máy (`edited_at`) muộn hơn thắng, xoá thắng sửa; hiện lịch sử sửa (spine AD-12) |
| Plugin đọc thông báo Android kém ổn định, mẫu thông báo ngân hàng thay đổi | Nhận sai hoặc sót giao dịch | Hàng chờ xác nhận; mẫu parse cập nhật qua Remote Config |
| Chính sách store (quyền đọc thông báo, mua trong app, Sign in with Apple) | Chậm duyệt | Đọc chính sách trước khi làm F10, F12 |
| Pháp lý dữ liệu tài chính | Phạt, mất uy tín | Checklist mục 9 |

**Câu hỏi mở**

- [ ] Giá và chu kỳ gói Premium (tháng, năm)?
- [ ] Giới hạn số quỹ ở bản miễn phí là bao nhiêu?
- [ ] Tên app và tên miền?
- [ ] Mức phí hiện tại của RevenueCat và Casso/SePay cho tài khoản cá nhân?
- [x] Đặt Firestore ở vùng nào? `asia-southeast1` (Singapore) (spine AD-16).

**Câu hỏi mở về mô hình dữ liệu (phát sinh từ F15–F27, cần chốt trước kiến trúc)**

- [x] Ngày bắt đầu kỳ tuỳ chỉnh (F20): tính lại trên máy; bỏ `monthly_summaries` (spine AD-2).
- [ ] Tách giao dịch (F21): giao dịch hiện chỉ có một `category_id`. Thêm danh sách dòng con (`splits[]`) và báo cáo tính theo dòng? (Để tới P2; spine Deferred.)
- [x] Đa tiền tệ (F27): lưu số nguyên có dấu theo đơn vị nhỏ nhất kèm mã tiền tệ ngay từ P1; tỷ giá là chuỗi thập phân (spine AD-10).
- [x] Giao dịch định kỳ (F16) do đâu sinh ra? App sinh trên máy, ID xác định (UUID v5) từ quy tắc + ngày nên hai máy không sinh trùng; không dùng Cloud Function (spine AD-7, AD-13).
- [ ] Thẻ tín dụng, vay nợ (F22, F23): thêm loại tài khoản (`loan`, `savings`, `receivable`...) và các trường ngày sao kê, hạn thanh toán, kế hoạch trả góp?
- [ ] Ảnh hoá đơn (F25): thêm Cloud Storage vào mục 5 và chi phí vào mục 12; giới hạn dung lượng bản miễn phí là bao nhiêu? (Cách lưu đã chốt ở spine AD-19; giới hạn là PRD Q3.)
- [ ] Định dạng file xuất của Money Manager trên Android (Excel hay file backup) để làm F15: cần lấy file mẫu thật từ máy đang dùng.

## 15. Đối chiếu với Money Manager (Realbyte)

Đối chiếu ngày 24/11/2026 từ mô tả trên App Store ([bản miễn phí](https://apps.apple.com/us/app/id560481810), [bản bỏ quảng cáo](https://apps.apple.com/us/app/id564730202)), [trang chủ Realbyte](https://realbyteapps.com/) và [đánh giá của CHOICE](https://www.choice.com.au/products/money/financial-planning-and-investing/creating-a-budget/realbyte-money-manager). Trang Google Play và Help Center chặn truy cập tự động nên chưa đối chiếu được các tính năng chỉ có trên Android (trả góp, Google Drive, Excel).

**Mô hình giá của app gốc:** miễn phí có quảng cáo, bản lite giới hạn 10 tài khoản; bản bỏ quảng cáo 5,99 USD trả một lần; dịch vụ đồng bộ dữ liệu thu riêng 2,49 USD/tháng hoặc 19,99 USD/năm.

**Người dùng app gốc phàn nàn:** không đồng bộ được giữa các máy; không tách được một hoá đơn ra nhiều danh mục; sao lưu và khôi phục khó hiểu; khó làm quen, không có hướng dẫn; chế độ quản lý trên PC hạn chế và khoá điện thoại trong lúc dùng.

**Điểm hơn của app này:** đồng bộ thời gian thực trong hộ có sẵn ở bản miễn phí (app gốc thu phí mà vẫn bị chê), hộ gia đình và phân quyền, bản web đầy đủ thay cho PC Manager, đọc thông báo biến động số dư, tách giao dịch (F21).
