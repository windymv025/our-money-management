# Sprint Change Proposal — Quảng cáo Gói Miễn phí, nguồn quyền lợi Gói, mã ưu đãi và trang quản trị (P3)

- **Ngày:** 11/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt phần quyết định (Vuong, 11/12/2026: vị trí, tần suất và quy tắc quảng cáo ở phần A; Premium miễn phí cho gia đình, quà tặng khuyến mãi, trang quản trị có thống kê, cấp và thu hồi Premium, thu hồi khi gian lận ở phần B). Chi tiết cách làm là `[ASSUMPTION]`, liệt kê ở mục 6. Đã áp dụng vào PRD, ARCHITECTURE-SPINE.md, EXPERIENCE.md, DESIGN.md, epics.md, sprint-status.yaml; chưa commit.
- **Phân loại:** Moderate. Hai epic P3 mới (Epic 17, 18; 12 story), ba FR mới (FR-69…FR-71), một CR mới (CR-11), ba AD mới (AD-32…AD-34). Không đổi story P1/P2 nào, không đổi dữ liệu sổ.

## 1. Tóm tắt vấn đề

**Nguồn:** quyết định của chủ sản phẩm, 11/12/2026, chuẩn bị ra mắt thương mại (P3). Loại: yêu cầu mới, không phải lỗi.

**A. Quảng cáo.** PRD FR-35 chỉ nói "quảng cáo vừa phải, không chen vào luồng ghi"; spine để AdMob ở Deferred. Vuong chốt bốn chỗ đặt và tần suất cụ thể sau khi xem mockup `ads-placements.html`.

**B. Quyền lợi Gói và vận hành.** Vuong muốn: gia đình mình dùng Premium miễn phí; thỉnh thoảng tặng Premium trong khuyến mãi; một trang quản trị có số người dùng, thời lượng và tần suất dùng app; cấp và thu hồi Premium, thu hồi khi phát hiện gian lận. PRD chỉ có Gói mua qua cửa hàng (FR-33); spine để "mô hình entitlement" ở Deferred; không có gì về quản trị.

**Mockup:** `ux-designs/…/mockups/free-plan-ads.html` (chép từ `build/mockups/ads-placements.html`; ảnh PNG không chép). Mockup dùng tên tab cũ (Tổng quan, Thêm) và nhãn QC màu hổ phách; tài liệu theo tên tab hiện tại và nhãn trung tính (DESIGN O-13). Phần B chưa có mockup.

## 2. Quyết định (Vuong, 11/12/2026)

### A. Quảng cáo ở Gói Miễn phí (P3; Premium bỏ hết)

| Chỗ | Quyết định |
|---|---|
| Home | Một thẻ native cao bằng một dòng Giao dịch, dưới "Gần đây"; nhãn "QC", viền đứt, ✕ ẩn 24 giờ; không đẩy ô Ghi nhanh hay số dư xuống |
| Sổ | Thẻ native giữa các khối ngày, khoảng một thẻ mỗi ~8 ngày có Giao dịch, tối đa 3 mỗi tháng đang xem; không bao giờ trong khối ngày; viền đứt, nhãn QC |
| Banner | Banner thích ứng mỏng (~50 dp) ngay trên bottom nav, chỉ ở Báo cáo, Tài khoản tiền, danh sách Kỳ; ẩn khi bàn phím mở và khi màn khoá app hiện |
| Video toàn màn | Chỉ sau khi lưu Giao dịch MỚI từ màn Ghi: snackbar "Đã lưu" (~0,8 giây) → về màn trước → đôi khi video; bỏ qua sau 5 giây, luôn đóng được. Tối đa 1 lần mỗi 4 lần lưu, cách nhau ≥ 10 phút, ≤ 4 lần mỗi ngày. Không bao giờ: 3 ngày đầu sau khi tạo Hộ, "Lưu & tiếp", widget, thông báo ghi nhanh, nhập file, sửa, xoá, offline |
| Chung | Màn nhập liệu không bao giờ có quảng cáo; tải lỗi → biến mất, không chừa chỗ; chỉ sau đồng ý (AD-24), không đồng ý → không cá nhân hoá; không gửi số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ; mỗi thẻ QC có link "Bỏ quảng cáo" tới màn Gói; video có thưởng tuỳ chọn (+5 Lượt AI) xác minh ở máy chủ (SSV) qua Cloud Function |

### B. Quyền lợi Gói, mã ưu đãi, trang quản trị (P3)

1. Premium miễn phí cho Vuong và gia đình; thỉnh thoảng tặng Premium trong khuyến mãi. Premium cấp và thu hồi được từ trang quản trị.
2. Trang quản trị có thống kê đơn giản: số người dùng, thời lượng phiên / sử dụng, mức độ thường xuyên dùng app.
3. Admin thu hồi được Premium khi phát hiện gian lận.

Phần còn lại của B (nguồn `store` · `grant` · `promo`, claim `admin`, Command quản trị, dấu ngày dùng, job thống kê, mã ưu đãi băm, dấu hiệu gian lận) là đề xuất của coordinator, ghi `[ASSUMPTION]`.

## 3. Phân tích ảnh hưởng (checklist)

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story gây ra | [N/A] | Không do story nào; yêu cầu mới cho P3 |
| 1.2 Loại vấn đề | [x] | Yêu cầu mới của chủ sản phẩm |
| 1.3 Bằng chứng | [x] | Mục 2, mockup `free-plan-ads.html` |
| 2.1 Epic hiện tại | [x] | Không đụng Epic 1–14. Chưa có epic P3 nào; tạo Epic 17 và 18. Số 15, 16 để dành cho PR #73 (`docs/party-gold`) |
| 2.2–2.5 Epic khác | [x] | Epic 17 dùng port `HouseholdPlanReader` của Story 12.9; Epic 18 thay adapter `FreeHouseholdPlanReader` bằng adapter đọc `server/plan` (sau công tắc `plan_source_enabled`). Story 17.5 cần epic Trợ lý AI (chưa có). Màn mua Gói (FR-33) chưa có epic; Epic 18 chỉ dựng mô hình và webhook |
| 3.1 PRD | [!] → [x] | FR-35 viết lại; FR-36, FR-40 thêm ý; FR-33 thêm câu về nguồn khác; FR-69, FR-70, FR-71 mới (§4.11); CR-11 mới; Q-ADS-1, Q-ADS-2, Q-ADM-1…Q-ADM-3 |
| 3.2 Spine kiến trúc | [!] → [x] | AD-32 (quảng cáo), AD-33 (quyền lợi nhiều nguồn), AD-34 (quản trị); AD-5, AD-6, AD-17, AD-24 thêm ý; Stack, cây seed, đường dẫn Firestore, bảng năng lực; Deferred: AdMob và mô hình entitlement đã chốt |
| 3.3 UX | [!] → [x] | EXPERIENCE: hai mục mới, màn S55–S60, UX-Q32…UX-Q35; DESIGN: 6 component mới, prose, O-13 |
| 3.4 Khác | [x] | Mockup đã chép. `firestore.rules`, Functions, `tool/admin/` do story sửa. Chính sách bảo mật (CR-2) phải thêm CR-4, CR-11 trước khi bật trên `prod` |
| 4 Hướng đi | [x] | Điều chỉnh trực tiếp: thêm hai epic P3 sau công tắc, không rollback, không đổi MVP |

**Vì sao Epic 18 tách khỏi Epic 17 (không gộp thành một epic "Gói, quảng cáo và quản trị"):** quảng cáo chỉ cần đọc Gói qua port và chạy sau `ads_enabled`; quyền lợi Gói và trang quản trị là nền máy chủ và công cụ vận hành, dùng được độc lập (tặng Premium cho gia đình). Epic 18 lại là điều kiện để bật quảng cáo trên `prod` (Premium từ mọi nguồn phải tắt quảng cáo). Hai epic giữ mỗi PR của `run_epic.sh --batch` vừa sức review (5 + 7 story). Thứ tự khuyên: Epic 18 trước, hoặc song song; Epic 17 chỉ bật trên `prod` sau Epic 18.

**Ảnh hưởng tới test khi merge riêng PR tài liệu này: không có test nào trên `main` hỏng.** Đã kiểm 11/12/2026 trên worktree `om-ads`: `flutter pub get`, `dart run build_runner build`, rồi `flutter test` 20 file test đọc DESIGN.md (`grep design_md.dart|DESIGN.md` dưới `test/`): tất cả qua.

- Không token cũ nào bị đổi hay đổi tên; không thêm màu vào `colors` (vẫn 84), không thêm hàng vào hai bảng §Độ tương phản.
- Chỉ thêm 6 khoá component: `ad-label`, `ad-native-card`, `ad-banner-slot`, `ad-interstitial`, `ad-rewarded-offer`, `admin-stat-tile` (77 component), chỉ tham chiếu token sẵn có.

**Ảnh hưởng kỹ thuật:**

- **Epic 17:** gói `google_mobile_ads` 9.3.0; port `AdsService` (`lib/services/ads_service.dart`), adapter `services/impl/ads/` (AdMob, NoAds), `FakeAdsService` trong `test/support/`; hàm thuần `domain/ads/` (đồng hồ tiêm vào); khoá Remote Config `ads_*`; Command `startRewardedAd`, HTTP function `admobRewardCallback`; Android manifest (App ID theo flavor); `app-ads.txt` trên Cloudflare.
- **Epic 18:** collection `entitlements`, `promo_*`, `revenuecat_events`, `admin_stats_daily`, `admin_user_meta`, `fraud_flags`, `users/{uid}/activity`; `effectivePlan` hai bản (Dart, TS) cùng bộ ca JSON; `defineCommand` thêm `requireAdmin`, `requireRecentAuthMinutes`; job `expireEntitlements`, `aggregateAdminStats`; HTTP `revenueCatWebhook`; bí mật `REVENUECAT_WEBHOOK_SECRET`, `PROMO_CODE_PEPPER`; script `tool/admin/set_admin_claim.ts`; route `/admin` (web); port `AdminApi`.

## 4. Thay đổi đã áp dụng (cũ → mới)

### PRD (`prds/prd-our-money-management-2026-11-24/prd.md`)

- `updated` → 2026-12-11.
- **FR-35** viết lại toàn bộ (cũ: một đoạn "quảng cáo vừa phải"): bốn chỗ đặt, tần suất, danh sách "không bao giờ", "Bỏ quảng cáo", tải lỗi biến mất, đồng ý và không cá nhân hoá, định dạng, chỉnh từ xa, không web / không Gói trả phí / không Thành viên trẻ em, không dữ liệu, `app-ads.txt`.
- **FR-36:** thêm công tắc theo chỗ đặt quảng cáo.
- **FR-40:** thêm video có thưởng +5 Lượt AI, tối đa 3 lần/ngày `[ASSUMPTION]`, máy chủ xác nhận.
- **FR-33:** thêm câu "Gói còn đến từ quà tặng và mã ưu đãi (FR-69)".
- **Mới:** FR-69 (nguồn quyền lợi Gói), FR-70 (mã ưu đãi), FR-71 (trang quản trị và thống kê), ở cuối §4.11; ghi chú đánh số ở đầu tài liệu (FR-62…FR-68 để dành cho PR #73).
- **Mới:** CR-11 (thống kê sử dụng, chính sách bảo mật, cơ sở xử lý chờ Q-ADM-1).
- §5 bảng P3: hàng quảng cáo mở rộng; §13: FR-35, FR-40, FR-69…FR-71 trong danh sách giả định; phạm vi P3 thêm FR-69…FR-71, CR-11.
- Câu hỏi mở: Q-ADS-1, Q-ADS-2, Q-ADM-1, Q-ADM-2, Q-ADM-3.

### ARCHITECTURE-SPINE.md

- `updated` → 2026-12-11; `binds` thêm FR-69…FR-71, CR-11; sơ đồ thêm "AdMob P3".
- **AD-5:** thêm Command P3 (`startRewardedAd`, `applyEntitlement`, `redeemCode`, `admin*`, job `aggregateAdminStats`, `expireEntitlements`) và hai HTTP function ngoại lệ (`admobRewardCallback`, `revenueCatWebhook`).
- **AD-6:** danh sách collection chỉ máy chủ ghi thêm các collection P3; claim `admin` không mở thêm Rules nào.
- **AD-17:** ngoại lệ Advertising ID cho SDK AdMob (chờ Q-ADS-2).
- **AD-24:** quảng cáo không có mục đồng ý riêng, luôn không cá nhân hoá; `ads_personalization` chỉ khi Q-ADS-1 mở.
- **Mới AD-32** (quảng cáo): port `AdsService`, `AdPlacement`, adapter AdMob / NoAds / Fake, hàm thuần `adsEligibility`, `bookAdSlots`, `nativeAdVisible`, `interstitialDecision` (đồng hồ tiêm vào, ngày theo giờ Việt Nam), bảng khoá Remote Config có mặc định và khoảng, ad unit ID theo flavor, luồng SSV (`reward_tickets`, `reward_transactions`, `server/ai_usage`), test.
- **Mới AD-33** (quyền lợi nhiều nguồn): `entitlements` (`store` · `grant` · `promo`), đi theo người nhận, `effectivePlan` Dart + TS cùng bộ ca, `recomputeHouseholdPlan` → `households/{hid}/server/plan`, job hết hạn, thu hồi (không thu hồi `store`), webhook RevenueCat, mã ưu đãi băm HMAC, `redeemCode`, iOS dùng Offer Codes.
- **Mới AD-34** (quản trị): claim `admin` qua script, `requireAdmin` + đăng nhập lại 15 phút, `audit_log` không xoá được, không bao giờ đọc sổ, route `/admin` web, dấu ngày dùng và Rules của nó, job thống kê hằng đêm bằng `count()`, thời lượng qua GA4, dấu hiệu gian lận, khoá tài khoản.
- Conventions: thư mục `ads`, `plan`, `admin`; khoá `ads_*`; Stack thêm `google_mobile_ads` 9.3.0; đường dẫn Firestore và cây seed thêm phần P3; `tool/admin/`.
- Bảng năng lực: thêm hàng quảng cáo, nguồn quyền lợi Gói, trang quản trị.
- **Deferred:** hàng AdMob gạch, "Đã chốt 11/12/2026 ở AD-32"; hàng mô hình entitlement: mô hình và webhook chốt ở AD-33, còn để sau màn mua và Command bị giới hạn bởi Gói; thêm hàng "Xuất Analytics sang BigQuery / Looker Studio".

### EXPERIENCE.md

- `updated` → 2026-12-11.
- Bảng màn: thêm S55 (Gói của bạn), S56–S60 (trang quản trị). S48–S54 để dành cho PR #73.
- IA Home: câu về thẻ quảng cáo P3.
- Component Patterns: 4 hàng quảng cáo + `admin-stat-tile`; State Patterns: 2 hàng quảng cáo.
- **Mục mới "Quảng cáo ở Gói Miễn phí (P3)"**: màn không bao giờ có quảng cáo, ① Home, ② Sổ, ③ banner, ④ video, ✕ ẩn 24 giờ, "Bỏ quảng cáo", video có thưởng, offline, đồng ý, trình đọc màn hình, Vai trò.
- **Mục mới "Gói, mã ưu đãi và trang quản trị (P3)"**: S23 hàng Gói, S55, câu kết quả đổi mã, Gói bị thu hồi, lối vào và khung trang quản trị, S56–S60, riêng tư của trang quản trị.
- Responsive: hàng quảng cáo. Câu hỏi mở: UX-Q32…UX-Q35. Sổ giả định: hai hàng.

### DESIGN.md

- `updated` → 2026-12-11.
- Frontmatter: thêm `ad-label`, `ad-native-card`, `ad-banner-slot`, `ad-interstitial`, `ad-rewarded-offer`, `admin-stat-tile` (trước `batch-action-bar`). Nhãn "QC" trung tính (`surface-container-highest` / `on-surface`), không dùng hổ phách của mockup.
- Prose: nhóm "Quảng cáo Gói Miễn phí (P3, Epic 17)" và "Gói, mã ưu đãi và trang quản trị (P3, Epic 18)"; một hàng Do's/Don'ts; O-13.

### epics.md

- Frontmatter `scope`; inventory FR-35 viết lại, FR-36, FR-40 cập nhật; FR-69, FR-70, FR-71, CR-11 mới.
- UX-DR466…UX-DR472 (quảng cáo), UX-DR473…UX-DR480 (Gói, quản trị). Không trùng UX-DR456…UX-DR465 của PR #73.
- Câu hỏi mở: UX-Q32…UX-Q35, O-13, Q-ADM-1…Q-ADM-3.
- Bảng phủ FR: FR-33, FR-34 (phần máy chủ) → Epic 18; FR-35 → Epic 17; FR-40 → Story 17.5 (một phần); FR-69…FR-71 → Epic 18.
- Epic List: khối "P3 — Ra mắt thương mại" với Epic 17 và Epic 18.
- **Epic 17: Quảng cáo ở Gói Miễn phí**
  - 17.1 Nền quảng cáo: AdsService, AdMob và cổng hiện quảng cáo
  - 17.2 Thẻ quảng cáo native ở Trang chủ và Sổ
  - 17.3 Banner mỏng ở Báo cáo, Tài khoản và danh sách Kỳ
  - 17.4 Video toàn màn sau khi lưu Giao dịch mới
  - 17.5 Video có thưởng nhận thêm Lượt AI, xác minh ở máy chủ
- **Epic 18: Nguồn quyền lợi Gói, mã ưu đãi và trang quản trị**
  - 18.1 Quyền lợi Gói từ nhiều nguồn
  - 18.2 Webhook RevenueCat cho Gói mua qua cửa hàng
  - 18.3 Quyền quản trị và khung trang quản trị
  - 18.4 Dấu ngày dùng và thống kê cho trang quản trị
  - 18.5 Quản trị người dùng: tặng, thu hồi Premium, khoá tài khoản
  - 18.6 Mã ưu đãi: tạo lô và đổi mã
  - 18.7 Dấu hiệu gian lận và xử lý tay
- Mỗi story có AC Given/When/Then đầy đủ; unit test hàm thuần với đồng hồ giả; widget test, test design-md, golden; Command test trên Emulator qua `firebase-functions-test`; test Rules; `integration_test` với adapter giả (`FakeAdsService`, `AdminApi` giả) hoặc Command trên Emulator, có `takeScreenshot`. Không test nào gọi AdMob, RevenueCat hay GA4 thật.

### sprint-status.yaml

Chạy `sprint_plan.py generate` (dry-run để lấy khoá, rồi chèn đúng khối để không định dạng lại `action_items`; dry-run sau đó báo `in_sync`, `validate` báo hợp lệ):

- `epic-17: backlog`, `17-1…17-5: backlog`, `epic-17-retrospective: optional`.
- `epic-18: backlog`, `18-1…18-7: backlog`, `epic-18-retrospective: optional`.
- `last_updated: 12-11-2026 12:00`. 142 mục cũ giữ nguyên trạng thái.

### Mockup

Đã thêm `mockups/free-plan-ads.html`. Ảnh PNG không chép.

## 5. Bàn giao

- **Phạm vi:** Moderate (thêm backlog P3; PO/DEV sắp thứ tự).
- **Người làm:** `run_epic.sh 18 --batch` rồi `run_epic.sh 17 --batch` khi tới P3, hoặc `bmad-build` từng story. Không chen vào pipeline Epic 12–16 đang chạy.
- **Thứ tự khuyên:** 18.1 → 18.2 → 18.3 → 18.4 → 18.5 → 18.6 → 18.7; 17.1 → 17.2 → 17.3 → 17.4; 17.5 sau epic Trợ lý AI.
- **An toàn khi merge:** mọi thứ sau công tắc Remote Config mặc định tắt: `ads_enabled`, `rewarded_enabled`, `plan_source_enabled`, `usage_markers_enabled`. Trang quản trị chỉ hiện với claim `admin`.
- **Cổng trước khi bật trên `prod`** (mỗi việc là "Ask Vuong"):
  - Quảng cáo: Epic 18 xong; màn Gói (để link "Bỏ quảng cáo" có đích); FR-47 (trang công khai), FR-48 (`app-ads.txt`); chính sách bảo mật có CR-4; tài khoản AdMob và ad unit `prod`; Vuong trả lời Q-ADS-1, Q-ADS-2, O-13.
  - Dấu ngày dùng và thống kê: Vuong trả lời Q-ADM-1, Q-ADM-3; chính sách bảo mật có CR-11.
  - Quản trị: chạy `tool/admin/set_admin_claim.ts` trên `prod` cho tài khoản Vuong.
  - Webhook RevenueCat trên `prod` chỉ khi có epic Gói trả phí (màn mua).
- **Thành công khi:**
  - Gói Miễn phí trên app thấy đúng bốn chỗ đặt với tần suất đã chốt; Gói trả phí từ bất kỳ nguồn nào không thấy quảng cáo; màn nhập liệu không bao giờ có quảng cáo.
  - Vuong tặng Premium trọn đời cho gia đình từ trang quản trị; Hộ thấy "Premium · Quà tặng" trong vòng 1 phút; thu hồi đưa Hộ về Miễn phí.
  - Mã ưu đãi đổi đúng một lần mỗi tài khoản mỗi lô; không đoán được, không lộ mã khác.
  - Trang quản trị hiện số người dùng, DAU/WAU/MAU, nhóm tần suất, Premium theo nguồn; link GA4 cho thời lượng; không màn nào hiện dữ liệu sổ hay tên Hộ; mọi thao tác có nhật ký.
  - Mọi test (unit, widget, Command, Rules, `integration_test` với adapter giả) qua.
- **Rủi ro:**
  - Trung bình: AdMob có thể không chấp nhận nhãn "QC" (O-13) hay đòi bố cục native khác.
  - Trung bình: dấu ngày dùng có thể cần đồng ý riêng (Q-ADM-1); khi đó thống kê chỉ gồm người đồng ý.
  - Thấp: `effectivePlan` hai bản lệch nhau; giảm bằng bộ ca JSON chung.
  - Thấp: sai lầm vận hành (thu hồi nhầm); giảm bằng lý do bắt buộc, đăng nhập lại, nhật ký.

## 6. Giả định chưa được Vuong xác nhận

**Quảng cáo (Epic 17)**

1. Các số tần suất chỉnh được qua Remote Config, mặc định đúng số đã chốt (bảng ở AD-32, kèm khoảng cho phép).
2. Quảng cáo chỉ tải sau đồng ý S2 và luôn không cá nhân hoá (CR-4); mở cá nhân hoá là Q-ADS-1.
3. SDK AdMob dùng Advertising ID, là ngoại lệ của AD-17 (Q-ADS-2).
4. Nhãn "QC" trung tính, không hổ phách như mockup (O-13).
5. Thẻ Home chỉ hiện khi quảng cáo đã tải xong lúc dựng màn; tải muộn thì chờ lần mở sau.
6. Thẻ ở Sổ đặt sau khối ngày thứ 8, 16, 24 có Giao dịch; Kỳ < 8 ngày có Giao dịch → không có; không có trong kết quả tìm kiếm / lọc.
7. Banner ở cả hai mục của Tài khoản tiền; "danh sách Kỳ" = Sổ › Tuần / Tháng (UX-Q32); cả bố cục expanded.
8. ✕ ẩn cả thẻ Home và thẻ Sổ 24 giờ, theo thiết bị.
9. Link "Bỏ quảng cáo" ẩn tới khi có màn Gói; banner không có link.
10. Video có thưởng: tối đa 3 lần/ngày, chờ máy chủ xác nhận tối đa 60 giây; callback SSV luôn trả 200.
11. `maxAdContentRating` PG; UMP chỉ cho EEA/UK.
12. "Lưu & tiếp" chưa có ở S11 (UX-Q33); quy tắc vẫn ghi sẵn.
13. Thẻ Home dưới "Gần đây" đẩy "Số dư" xuống (UX-Q34), ngược câu "không đẩy số dư xuống" nếu hiểu theo nghĩa rộng.

**Quyền lợi Gói, mã ưu đãi, quản trị (Epic 18)**

14. Quà tặng và mã ưu đãi đi theo người nhận như Gói mua; người nhận áp cho một Hộ (Q-ADM-2). Chốt câu hỏi "Gói đi theo người mua" của spine theo hướng đó.
15. Gói hiệu lực = tier cao nhất đang hiệu lực, bằng nhau thì hạn xa nhất; client cũng tính lại để hết hạn có hiệu lực ngay.
16. Thời hạn quà tặng: 1, 3, 12 tháng hoặc trọn đời; mã ưu đãi: 1, 3, 12 tháng.
17. Gói mua (`store`) không thu hồi từ OurMoney; trang quản trị dẫn sang Play Console / RevenueCat.
18. Claim `admin` chỉ đặt bằng script; thao tác thay đổi đòi đăng nhập trong 15 phút.
19. Trang quản trị chỉ trên bản web (UX-Q35); tìm người dùng theo email, không liệt kê hết; không hiện tên Hộ.
20. Dấu ngày dùng thuộc xử lý cốt lõi (vận hành, an ninh, chống gian lận), không cần đồng ý riêng (Q-ADM-1); giữ 13 tháng (Q-ADM-3).
21. Thống kê tính hằng đêm lúc 01:00 giờ Việt Nam; DAU/WAU/MAU từ `last_active_on`; nhóm tần suất 1, 2–7, 8–20, 21+.
22. Thời lượng sử dụng không tự đo, chỉ link GA4 (chỉ người đồng ý Analytics); BigQuery / Looker Studio để sau.
23. Mã ưu đãi lưu dạng HMAC-SHA256 với pepper trong Secret Manager; mã hiện một lần khi tạo; dạng `PREFIX-XXXX-XXXX-XXXX`, 60 bit.
24. Giới hạn đổi mã: 5 lần/giờ theo tài khoản, 10 lần/ngày theo thiết bị; `device_hash` do máy chủ tính.
25. Ngưỡng dấu hiệu gian lận (3 tài khoản / thiết bị / 30 ngày; 5 lần / 10 phút; 3 lần App Check thất bại / 24 giờ; hoàn tiền sau ≥ 3 ngày dùng); không gì tự thu hồi.
26. Người bị thu hồi thấy "Đã thu hồi" và "Liên hệ hỗ trợ nếu bạn nghĩ đây là nhầm lẫn".
27. App iOS (sau này) không có ô nhập mã; dùng Offer Codes của Apple.
28. Epic 17, 18 là số kế tiếp sau khi PR #73 lấy 15, 16; S55–S60 sau khi PR #73 lấy S48–S54; FR-69…FR-71 sau khi PR #73 lấy FR-62…FR-68.
