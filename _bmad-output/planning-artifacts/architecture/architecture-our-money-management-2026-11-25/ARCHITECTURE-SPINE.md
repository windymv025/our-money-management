---
name: 'OurMoney'
type: architecture-spine
purpose: build-substrate
altitude: feature
paradigm: 'Ports & Adapters (hexagonal), client offline-first trên cache Firestore với một cổng ghi duy nhất, thao tác vượt ranh giới tin cậy đi qua Command phía máy chủ'
scope: 'App Flutter (Android + web ở P1, iOS ở P3), backend Firebase, hosting Cloudflare; đủ cho P1 và giữ đường cho P2/P3'
status: final
created: '2026-11-25'
updated: '2026-12-13'
binds: [FR-1..FR-79, NFR-1..NFR-12, CR-1..CR-12]
sources:
  - ../../prds/prd-our-money-management-2026-11-24/prd.md
  - ../../prds/prd-our-money-management-2026-11-24/addendum.md
  - ../../ux-designs/ux-our-money-management-2026-11-24/EXPERIENCE.md
  - ../../ux-designs/ux-our-money-management-2026-11-24/DESIGN.md
  - ../../../../docs/tong-quan-ky-thuat.md
companions: []
---

# Architecture Spine — OurMoney

## Design Paradigm

**Ports & Adapters (hexagonal).** `domain/` là lõi Dart thuần, không biết Flutter, Firebase hay đường dẫn dữ liệu. Mọi I/O đi qua port do `domain/` khai báo; `data/` và `services/impl/` là adapter. Client là **offline-first**: đọc, ghi, báo cáo chạy trên dữ liệu trong cache Firestore của máy; mọi lần ghi sổ đi qua **một cổng ghi** (`LedgerWriter`, AD-20); máy chủ chỉ chạy **Command** (AD-5).

```mermaid
flowchart TD
  P[presentation/ — widget + provider Riverpod] --> D[domain/ — entity, use case, port, hàm báo cáo thuần]
  A[app/ — bootstrap, DI, router, flavor] --> P
  A --> DA
  A --> SI
  DA[data/firestore — LedgerWriter, outbox, sync, DTO, repository] --> D
  DM[data/memory — adapter cho test] --> D
  SI[services/impl — Auth, ErrorReporter, Remote Config, push, local notifications, home_widget, AdMob P3] --> S[services/ — interface]
  S --> D
  DA -. chỉ nơi này import SDK dữ liệu .-> FS[(Firebase SDK)]
  SI -. chỉ nơi này import SDK dịch vụ .-> FS
```

```mermaid
flowchart LR
  UC[use case] -->|mọi lần ghi sổ| LW[LedgerWriter]
  LW --> OB[(outbox trên máy)]
  LW --> FC[(cache Firestore)]
  FC <-->|SDK đồng bộ| SV[(Firestore)]
  SV -->|listener delta| SY[sync]
  SY --> ST[LedgerStore theo Hộ]
  LW -->|bản lạc quan| ST
  ST --> RP[hàm báo cáo thuần]
  UC -->|cần mạng| CMD[Command]
  CMD --> SV
```

## Invariants & Rules

### AD-1 — Phân lớp và hướng phụ thuộc `[ADOPTED]`

- **Binds:** all
- **Prevents:** gọi Firebase trong widget; nghiệp vụ rải ở màn hình; đổi backend phải sửa giao diện (NFR-7).
- **Rule:** phụ thuộc chỉ theo sơ đồ trên. Chỉ `data/` và `services/impl/` được import SDK Firebase, AdMob, RevenueCat. `presentation/` chỉ gọi use case qua provider. **Chỉ use case được ghi**, và mọi lần ghi dữ liệu sổ đi qua `LedgerWriter` (AD-20). Use case trả `Result<T, Failure>` (sealed); không exception nào vượt ra khỏi `domain/`. Mã native (widget Android, thông báo ghi nhanh, ô Cài đặt nhanh, Kotlin) không bao giờ ghi dữ liệu. Ghi đè skill `flutter-apply-architecture-best-practices` (không ChangeNotifier MVVM, không thư mục `ui/`).

### AD-2 — Kho trên máy là cache Firestore; báo cáo là hàm Dart thuần

- **Binds:** FR-7, FR-9, FR-10, FR-20, FR-23..FR-27, FR-54, NFR-1, NFR-2, NFR-4, NFR-5
- **Prevents:** mỗi tính năng tự query Firestore; tổng hợp phía máy chủ bằng trigger; mã báo cáo dính Firestore; cache tự dọn làm mất Giao dịch cũ khỏi báo cáo.
- **Rule:**
  - Cache Firestore bật persistent và **không giới hạn kích thước trên mọi nền tảng**. Ngoại lệ: chế độ "Máy dùng chung" trên web dùng cache bộ nhớ (AD-15).
  - Mỗi Hộ đang mở có đúng một `LedgerStore` trong bộ nhớ, được nuôi bởi sync (AD-21) và bản lạc quan của `LedgerWriter`. Mọi màn hình và báo cáo đọc từ store này.
  - Số dư, tổng, báo cáo, Ngân sách, Carry-over, tài sản ròng, tìm kiếm, lần lặp sắp tới là **hàm thuần trong `domain/`** nhận danh sách entity, không biết nguồn dữ liệu. Không lưu bảng tổng hợp nào ở P1 (bỏ `monthly_summaries` của addendum).

### AD-3 — Hai vùng dữ liệu: sổ chung và vùng riêng theo lần làm Thành viên

- **Binds:** FR-5, FR-6, FR-13, FR-15..FR-17, FR-22, FR-24..FR-26, FR-28, FR-29, FR-31, FR-41, FR-51, FR-52, FR-56, FR-57
- **Prevents:** riêng tư Tài khoản riêng chỉ là ẩn trên giao diện; lộ số Tài khoản riêng hay dòng tiền nội bộ qua ID; Quỹ cũ sống lại khi người cũ vào lại Hộ; tiền "nhảy" Quỹ giữa hai máy của chủ Quỹ.
- **Rule:**
  - Mỗi lần vào Hộ có một `membership_id` mới, lưu ở `members/{uid}` và ở `memberships/{membership_id}` (`uid`, `status`; chỉ Command ghi) để Rules tra được `pf:{m}` ra người. Vùng riêng là `households/{hid}/private/{membership_id}/…`, chỉ người giữ membership đó đọc, ghi, và chỉ khi membership `active` (AD-23). **Chủ hộ không có ngoại lệ.**
  - Vùng riêng chứa:
    - Tài khoản riêng (`accounts`, mọi `type` trừ thẻ và `gold`, từ 31/12/2026; `group_id` trỏ tới nhóm riêng, hoặc nhóm của Hộ với dữ liệu trước Story 24.19; kể cả Tài khoản riêng bằng vàng, `type: fund`, AD-31) và Loại vàng riêng (`currencies`, AD-31);
    - nhóm của Tài khoản riêng (`account_groups`, Story 24.19): chỉ người giữ vùng đọc, ghi, nên tên nhóm không lộ cho ai; nhóm chung và nhóm riêng không chứa Tài khoản của nhau, trừ Tài khoản riêng còn nằm trong nhóm chung từ trước, app chép thành nhóm riêng cùng tên khi chủ của nó sắp xếp hoặc đổi tên nhóm;
    - Thu/Chi trong Tài khoản riêng, kể cả khoản Chi phí khi nguồn là Tài khoản riêng;
    - Chuyển khoản giữa hai Tài khoản riêng của **cùng** một người;
    - `transfer_sides/{txId}`;
    - Lịch sử sửa, Mẫu, quy tắc định kỳ, ảnh có dính Tài khoản riêng;
    - `default_receiving_fund_id`.
  - Chuyển khoản giữa sổ chung và một Tài khoản riêng, hoặc giữa Tài khoản riêng của hai người khác nhau, nằm ở sổ chung. Phía Tài khoản riêng **luôn** là bí danh `pf:{membership_id}`. Thu/Chi ở sổ chung không bao giờ mang `pf:`.
  - `transfer_side = {side: source|dest, fund_id, to_amount?, to_fx_to_main?}`.
    - Chỉ-cho-tạo. Đổi Quỹ chỉ bằng thao tác `repin` của chủ Quỹ. Khôi phục một Chuyển khoản đã xoá thì `repin` lại nếu Quỹ cũ không còn.
    - Chuyển khoản do chính chủ Quỹ tạo (ra khỏi hoặc vào Tài khoản riêng của mình) ghi `transfer_side` **cùng batch** lúc tạo.
    - Chuyển khoản người khác tạo vào `pf:{m}` được ghim bởi đúng một use case (`PinIncomingPrivateTransfers`), chạy sau khi cả listener sổ chung và listener vùng riêng đã có snapshot từ máy chủ (AD-21). Nếu tiền tệ Chuyển khoản khác tiền tệ Quỹ, use case ghi `to_amount` và `to_fx_to_main`.
  - Quyền trên Chuyển khoản có `pf:`:
    - Chỉ người tạo sửa, xoá, khôi phục được.
    - Chuyển **ra** khỏi `pf:{m}` chỉ do người giữ `m` tạo.
    - Chuyển **vào** `pf:{m}` do mọi Thành viên được ghi tạo, khi `m` đang `active` và `accepts_private_transfers = true` (Q15).
  - Quỹ đang là Tài khoản nhận tiền mặc định không lưu trữ được.
  - Dữ liệu chỉ của một người dùng (gợi ý ghi chú, cài đặt nhắc, thiết bị và token push, màn mở đầu, màu Thu/Chi, chủ đề màu, kiểu màu icon Danh mục, ngôn ngữ, cỡ chữ) nằm ở `users/{uid}/…`.
  - Khi membership kết thúc (rời Hộ, bị xoá, xoá tài khoản), Command **xoá hẳn** vùng riêng của nó. Chuyển khoản cũ vẫn hiện "Tài khoản riêng" với người khác (FR-6).

### AD-4 — Bí danh Tài khoản riêng: giải khi đọc ở adapter, đặt lại khi ghi ở LedgerWriter

- **Binds:** FR-13 và mọi bề mặt ở AD-3
- **Prevents:** màn hình tự ghép đường dẫn; mapper ngoài (Lịch sử sửa, Mẫu, định kỳ, nhập file) ghi ID thật của Tài khoản riêng ra sổ chung.
- **Rule:**
  - Hai phía Tài khoản tiền trên Giao dịch có kiểu sealed `AccountRef = Owned(accountId) | PrivateFundOf(membershipId)`. Entity Tài khoản tiền mang `visibility: shared | private(membershipId)`.
  - Khi đọc, chỉ adapter `data/firestore/` gộp sổ chung với vùng riêng của người đang đăng nhập và đổi `PrivateFundOf(của mình)` thành `Owned(fundId)` qua `transfer_sides`.
  - Khi ghi, chỉ `LedgerWriter` chọn vùng và đặt lại bí danh cho **mọi** collection, kể cả `before/after` của Lịch sử sửa.
  - Rules từ chối mọi tham chiếu Tài khoản tiền ở sổ chung không phải ID trong `households/{hid}/accounts` hoặc `pf:{…}`.

### AD-5 — Command phía máy chủ cho thao tác vượt ranh giới tin cậy

- **Binds:** FR-3, FR-4, FR-6, FR-31, FR-33, FR-34, FR-37..FR-40, FR-47, FR-56 (web), FR-61 (web), FR-68, FR-72, CR-1, CR-8, CR-10, CR-12
- **Prevents:** nghiệp vụ lọt vào Rules hoặc trigger; tự phong Chủ hộ; hai Chủ hộ khi hai máy offline cùng chuyển quyền; xoá cứng mà máy khác không bao giờ biết.
- **Rule:**
  - Command là callable hoặc scheduled Cloud Function viết bằng **TypeScript**, tên động từ camelCase, **cần mạng**; giao diện báo "Cần mạng".
  - Danh sách P1:
    - `createHousehold`, `redeemInvite`, `changeRole`, `removeMember`, `leaveHousehold`, `transferOwnership`, `deleteHousehold`;
    - `deleteAccount` (dùng cả trong app lẫn trang web công khai);
    - `recordConsent`;
    - `createMcpToken`, `revokeMcpToken`, `approveMcpAuthorization` (AD-26);
    - `sendDueReminders` (chạy theo lịch, Web Push);
    - `setAnnouncementTopic` (đăng ký/huỷ token Web Push của thiết bị vào topic thông báo chung, AD-29; thêm 08/12/2026).
    - `refreshMarketPrices` (chạy theo lịch, lấy giá vàng và tỷ giá vào `market_prices/latest`; không đọc, không ghi dữ liệu Hộ; AD-31).
    - `purgeNutritionProfile` (xoá hẳn một hồ sơ ăn uống cùng thực đơn và nhật ký cân của nó; AD-35; thêm 13/12/2026).
    - `purgeAccount` (xoá vĩnh viễn một Tài khoản tiền **đã xoá**: ghi `purged_at` lên nó và các thẻ ghi nợ đã xoá gắn với nó, rồi xoá cứng Thu/Chi của chúng cùng lịch sử sửa và ảnh; Chuyển khoản và document Tài khoản tiền ở lại; FR-7, AD-12; thêm 30/12/2026).
    - `moveAccountToPrivate` (chuyển một Tài khoản tiền chung thành Tài khoản riêng của Chủ hộ gọi nó; FR-7, FR-13, AD-3, AD-22; thêm 30/12/2026):
      - Quỹ có ID mới trong vùng riêng; document cũ thành xác ghi `purged_at`, bỏ tên và số dư, nên Rules từ chối mọi lần ghi muộn vào nó.
      - Sau commit dời theo trang, tiếp tục được bằng job `jobs/move_to_private:{hid}:{account_id}` (gọi lại, hoặc `aggregateAdminStats` chạy tiếp mỗi đêm): Thu/Chi và Chuyển khoản giữa hai Tài khoản riêng của chính người đó sang vùng riêng với cùng ID, để lại xác ghi `moved: true`; Chuyển khoản khác đổi sang bí danh `pf:` kèm `transfer_side`; Lịch sử sửa, ảnh, Mẫu và quy tắc định kỳ theo cùng. Ảnh nhận ID mới, UUID v5 từ ID cũ và ID Quỹ, vì app giữ ảnh hai vùng chung một bảng theo ID.
      - Sau đó người đã tạo Chuyển khoản đi ra từ tài khoản cũ không sửa, xoá được nó nữa; chỉ người giữ Quỹ (`creatorOrFundHolder`).
      - Đây là ngoại lệ của quy tắc "chỉ người tạo dời Giao dịch của mình" (AD-22): Command dời cả khoản người khác tạo, `created_by` giữ nguyên.
  - Từ P2–P3 thêm Command cho đồng ý của cha mẹ (CR-8), Gói, thao tác bị giới hạn bởi Gói, và proxy Trợ lý AI.
  - Mọi thay đổi Thành viên đi qua Command.
  - P3, Gói và quản trị (AD-33, AD-34; thêm 11/12/2026): `applyEntitlement`, `redeemCode`; Command quản trị `admin*` (kiểm claim `admin`): `adminGetStats`, `adminSearchUsers`, `adminGetUser`, `adminGrantPlan`, `adminRevokeEntitlement`, `adminSetUserDisabled`, `adminSetRedeemBlocked`, `adminCreatePromoBatch`, `adminListPromoBatches`, `adminSetPromoDisabled`, `adminListFraudFlags`, `adminResolveFraudFlag`; chạy theo lịch: `aggregateAdminStats`, `expireEntitlements`. HTTP function `revenueCatWebhook` (ngoại lệ như `mcp`): chỉ ghi `entitlements` nguồn `store`.
  - P3, quảng cáo (AD-32; thêm 11/12/2026): `startRewardedAd` (callable, phát vé thưởng). Ngoại lệ thứ hai: HTTP function `admobRewardCallback` nhận xác nhận phía máy chủ (SSV) của AdMob; nó chỉ cộng thưởng theo vé, không ghi sổ.
  - Ngoại lệ: endpoint MCP là HTTP function, không phải callable; nó không ghi sổ, chỉ ghi đề xuất, token, trạng thái OAuth (AD-26).
  - Command xoá thì trước hết ghi xác ghi (`deleted_at` + `server_updated_at`) để máy khác thấy, rồi mới xoá cứng.
  - `deleteAccount` và `deleteHousehold`:
    - đòi người dùng vừa đăng nhập lại (`auth_time` ≤ 5 phút);
    - chạy như job tiếp tục được (document job chỉ máy chủ ghi);
    - `deleteAccount` thu hồi refresh token và đặt xác ghi `users/{uid}.deleted_at`; Rules từ chối mọi lần ghi của `uid` đã có xác ghi này.
  - Mã mời ngẫu nhiên ≥ 128 bit, hết hạn, giới hạn số lần thử.
  - Mọi Command ghi một dòng vào `audit_log` (chỉ máy chủ ghi). Dòng này không chứa số tiền hay ghi chú.
  - **Không trigger Firestore nào chứa nghiệp vụ.**

### AD-6 — Security Rules chỉ kiểm tra vai trò, sở hữu và toàn vẹn

- **Binds:** FR-5, FR-13, NFR-6
- **Prevents:** Rules ôm nghiệp vụ; người đã rời vẫn đọc, ghi; app tự cấp quyền hay sửa Gói.
- **Rule:**
  - "Là Thành viên" nghĩa là: `members/{auth.uid}` tồn tại, `status == active`, và Hộ chưa bị xoá. Vai trò chỉ đọc từ `members/{uid}.role`; `owner_uid` trên Hộ chỉ là bản sao do Command ghi.
  - Các document chỉ máy chủ ghi:
    - `members`, trừ các trường công khai tự ghi ở AD-23; `memberships`;
    - `households/{hid}/server/plan` và mọi trường Gói, entitlement;
    - `audit_log`, `consents`, `config/app`, document job;
    - `market_prices/*` (ảnh chụp giá vàng và tỷ giá, AD-31);
    - P3 (AD-33, AD-34): `entitlements`, `promo_batches`, `promo_codes`, `promo_redemptions`, `admin_stats_daily`, `admin_user_meta`, `fraud_flags`, `reward_tickets`, `reward_transactions`; client không đọc được gì trong số này, trừ chủ `entitlements` và chủ vé thưởng đọc bản của mình; tài khoản có claim `admin` cũng không đọc thẳng (mọi dữ liệu quản trị đi qua Command, AD-34);
    - `mcp_tokens`, `mcp_oauth_clients`, `mcp_oauth_requests`, `mcp_oauth_codes`, `mcp_oauth_grants`; tạo đề xuất trong `private/{membership_id}/proposals` (chủ vùng riêng chỉ đổi `status`, `resolved_at`) (AD-26).
  - Cài đặt Hộ tách thành document nhỏ `settings/{period|display|currency|integrations|nutrition}`, do Chủ hộ ghi (`nutrition`: AD-35).
  - Rules ngoài ra chỉ kiểm tra: chủ sở hữu (vùng riêng, `pf:`, `users/{uid}`), và các bất biến ở AD-4, AD-12, AD-13, AD-25, AD-27, AD-35.
  - Bật App Check cho Firestore, Functions, Storage, trừ HTTP function `mcp` (AD-26). Mỗi rule có test trên Emulator, chạy trong CI.

### AD-7 — Định danh

- **Binds:** all
- **Prevents:** ID tự sinh của Firestore làm khoá; trùng lần lặp, trùng dòng nhập, trùng Ngân sách khi hai máy hoặc hai lần chạy cùng tạo.
- **Rule:**
  - Mặc định ID là UUID v7 do app sinh. Liên kết bằng ID dạng chuỗi, không dùng document reference.
  - Dùng **UUID v5 xác định** chỉ ở các chỗ sau:
    - lần lặp định kỳ: `(rule_id, ngày lặp)`;
    - dòng nhập file: `(hid, nguồn, dấu vân tay dòng)`; với file sao lưu Money Manager (`.mmbak`, Story 9.5) dấu vân tay là `(bảng, uid của Money Manager)`, Chuyển khoản lấy `txUidTrans` chung của hai dòng, nên nhập lại một bản sao lưu mới hơn ra cùng ID;
    - Ngân sách: `(category_id, nhãn Kỳ)`;
    - dấu "Đã mua" của Ăn uống: `(hid, "nutrition:tick:" + range_key + ":" + food_id)`; món tạo từ đề xuất AI: `(proposal_id, chỉ số món)` (AD-35, AD-36);
    - bản ghi đi kèm: `(primary_id, vai_trò)`; với mục Lịch sử sửa, `vai_trò` là `history:{write_id}` (AD-12), nên mỗi lần ghi có đúng một mục và máy biết mục đó đã lên máy chủ hay chưa; thay đổi bị từ chối dùng `vai_trò` là `rejected:{write_id}`;
    - bản ghi hệ thống mỗi Hộ có đúng một: `(hid, vai_trò)`, ví dụ Danh mục điều chỉnh số dư `adjustment-category:{kind}`, nên hai máy cùng tạo lúc offline vẫn ra một document.

### AD-8 — Hình dạng Giao dịch và bản ghi đi kèm

- **Binds:** FR-8, FR-14, FR-17, FR-19, FR-30, FR-37, FR-50..FR-53, FR-57
- **Prevents:** mỗi tính năng thêm một "loại" Giao dịch; phí, ảnh, Trả góp, Lịch sử sửa lệch khỏi bản ghi chính.
- **Rule:**
  - `kind` chỉ có `income | expense | transfer` (sealed).
  - Điều chỉnh, phí, định kỳ, sao chép, nhập, AI là trường `origin` hoặc liên kết, không phải `kind`. Giá trị `origin`: `normal`, `adjustment`, `fee`, `recurring`, `copy`, `import`, `ai` (Giao dịch thêm từ đề xuất của AI, AD-26; dùng chung cho Trợ lý AI P3).
  - Chuyển khoản không có `category_id`. Không Giao dịch nào có trường Quỹ.
  - Tag là mảng chuỗi trên Giao dịch; danh sách Tag là phép suy ra.
  - `event_id` (Đám tiệc, AD-30) là liên kết tuỳ chọn trên Thu/Chi, không phải `kind` hay `origin`; Đám tiệc và Khách mời không là bản ghi đi kèm.
  - Bản ghi đi kèm mang ID của bản ghi chính:
    - khoản Chi phí (`fee_of`);
    - ảnh (`attachments`, AD-19);
    - Lịch sử sửa;
    - kế hoạch Trả góp;
    - `transfer_side`.

    Bản ghi đi kèm được ghi, sửa, xoá **cùng batch** với bản ghi chính, trừ hai ngoại lệ:
    - `transfer_side` của Chuyển khoản do người khác tạo: máy chủ Quỹ ghim và dọn sau (AD-3);
    - kế hoạch Trả góp: sửa riêng được, Lịch sử sửa của nó gắn vào `transaction_id` của bản ghi chính.
  - Tạo mới không sinh mục Lịch sử sửa, trừ bản ghi đi kèm được tạo bởi một lần sửa bản ghi chính (ví dụ thêm phí khi sửa Chuyển khoản): nó có mục `create` trong cùng batch, để Lịch sử sửa thấy phí được thêm và bản sửa bị từ chối vẫn giữ được phí (retro Epic 3, B1/B6). Phí có ID cố định, nên thêm lại phí đã bỏ, hoặc phí máy khác vừa thêm, là một `create` ghi đè lên document cũ; Rules nhận nó như một `update` (AD-12).

### AD-9 — Ngày của Giao dịch

- **Binds:** FR-17, FR-23..FR-26, FR-54, FR-55, NFR-12
- **Prevents:** Giao dịch nhảy ngày hoặc Kỳ giữa hai màn, hai máy, hay sau khi sửa.
- **Rule:**
  - `occurred_on` (`YYYY-MM-DD`) là **nguồn sự thật** của ngày lịch, do người chọn ngày đặt.
  - `occurred_at` (UTC) chỉ dùng để sắp xếp, và không bao giờ được dùng để suy lại `occurred_on`. Ngoại lệ duy nhất là lúc tạo bằng "bây giờ".
  - Mọi cách gom theo ngày, tuần, Kỳ, tháng, năm, báo cáo, Ngân sách, Carry-over chỉ dùng `occurred_on`.
  - Mốc ngày của hệ thống (Lượt AI, hạn huỷ đề xuất) dùng giờ Việt Nam.

### AD-10 — Tiền và tỷ giá

- **Binds:** FR-9, FR-11, FR-14, FR-24..FR-26, FR-45, FR-50, FR-53, FR-66..FR-68
- **Prevents:** sai số do `double`; nhầm chiều tỷ giá; quy đổi sai 100 lần vì số chữ số thập phân.
- **Rule:**
  - Số tiền là số nguyên có dấu theo đơn vị nhỏ nhất, kèm mã tiền tệ: mã ISO 4217, hoặc **mã vàng** `XAU-<CHI|LUONG|GRAM>-<UUID v7>` của một Loại vàng (AD-31). Số chữ số thập phân là thuộc tính của tiền tệ, suy ra từ mã chỉ trong `domain/money/`: VND 0, mã ISO khác 2; vàng theo đơn vị (CHI 2, LUONG 3, GRAM 2).
  - Tỷ giá là chuỗi thập phân, không bao giờ là `double`, và chỉ có hai trường tên cố định:
    - `fx_to_main`: số đơn vị lớn Tiền chính cho 1 đơn vị lớn của tiền tệ Giao dịch;
    - `to_fx_to_main`: dùng cho phía đích của Chuyển khoản khác tiền tệ, kèm `to_amount`.
  - Tỷ giá nguồn→đích chỉ suy ra để hiển thị.
  - Quy đổi **chỉ qua một hàm trong `domain/money/`**. Hàm này chỉnh số mũ theo số chữ số thập phân và làm tròn half-even, tự viết vì `Decimal.round` làm tròn nửa lên.
  - Tỷ giá hiện hành của Hộ (`currencies/{code}.fx_to_main`, kể cả giá quy đổi của Loại vàng) chỉ đổi bằng thao tác chủ động của Chủ hộ. Giá vàng và tỷ giá lấy tự động (AD-31) chỉ là gợi ý, trừ khi Chủ hộ đã bật "Tự áp dụng giá thị trường": khi đó tỷ giá hiện hành **hiệu lực** dùng để điền sẵn và định giá là kết quả của hàm thuần `effectiveRate` trong `domain/money/`, không ghi gì. Giao dịch đã lưu không bao giờ đổi tỷ giá. Giá của Loại vàng riêng (AD-31) không phải tỷ giá của Hộ: chỉ chính chủ vùng riêng đổi.

### AD-11 — Giá trị suy ra không bao giờ được lưu `[ADOPTED]`

- **Binds:** FR-7, FR-9, FR-10, FR-23..FR-27, FR-50, FR-54, FR-67
- **Prevents:** số dư lưu cứng lệch Giao dịch; bật/tắt cài đặt phải ghi lại sổ; ba màn dùng ba cách lọc khác nhau.
- **Rule:**
  - Số dư, tổng, dư nợ, số phải trả, tài sản ròng, "chép Ngân sách Kỳ trước" luôn được tính.
  - Ăn uống: mục tiêu kcal, tổng ngày, thâm hụt, bảng tuần, cân kế hoạch, danh sách đi chợ luôn được tính bằng hàm thuần của `domain/nutrition/` (AD-35).
  - Giá trị quy đổi của Tài khoản vàng và Tài khoản riêng bằng vàng (FR-67) = Số dư theo đơn vị vàng × tỷ giá hiện hành hiệu lực lúc xem (AD-10, AD-31); không lưu, và đổi giá không ghi vào Giao dịch. Tài khoản riêng bằng vàng chỉ vào tổng, tài sản ròng của chủ Quỹ, như mọi Tài khoản riêng (AD-3).
  - Các cài đặt lúc tính báo cáo (FR-50, FR-54, Kỳ, ngày đầu tuần, Danh mục con, loại trừ Điều chỉnh) và việc xoá Tài khoản tiền **không bao giờ ghi vào Giao dịch**.
  - Việc Giao dịch có hiện hay không, và nó góp gì vào số dư, do **một** cặp hàm domain quyết định (`ledgerVisibility`, `balanceContribution`). Mọi tính năng dùng cặp hàm này.

### AD-12 — Giao thức ghi

- **Binds:** all ghi dữ liệu, FR-14, FR-15, FR-20, NFR-1
- **Prevents:** bản sửa cũ đồng bộ muộn đè bản sửa mới; bản app cũ xoá mất trường mới; leo thang quyền qua `created_by`; giằng co khôi phục.
- **Rule:**
  - Mọi lần ghi mang:
    - `write_op ∈ {create, update, delete, restore, repin, move_out, move_in}`;
    - `edited_at` (giờ máy), `updated_by`, `schema_version`;
    - `write_id`: UUID v7 của batch, giống nhau trên mọi document trong batch (AD-20);
    - `server_updated_at = serverTimestamp()`, đặt cả trong Command; Rules bắt `server_updated_at == request.time`.
  - Rules kiểm:
    - `create` chỉ khi document chưa có; mọi thao tác khác chỉ khi đã có. Tạo trùng một ID xác định (AD-7) bị từ chối, và `LedgerWriter` coi đó là thành công.
    - `id`, `created_by`, `created_at`, `kind` bất biến, kể cả trên xác ghi.
    - `schema_version` không lùi, và không dưới `config/app.min_write_schema`.
  - **Bản sửa có `edited_at` muộn hơn thắng** (FR-15). Quy tắc này chỉ áp cho `update`: Rules nhận `update` chỉ khi `edited_at` mới hơn bản đang lưu và không vượt quá `request.time` + 5 phút. Máy lệch đồng hồ quá 5 phút nhận lỗi "Kiểm tra giờ trên máy".
  - **Gửi lại đúng một lần ghi không bị coi là xung đột:** Rules nhận `update`, `delete`, `restore` khi `write_id` và `edited_at` trùng đúng bản đang lưu (lần gửi lại của chính lần ghi đó, do Firestore tự gửi lại hoặc outbox gửi lại). Nhờ vậy gửi đôi không sinh "bản sửa cũ hơn" giả.
  - App chỉ xoá mềm (`deleted_at`). **Xoá thắng sửa, bất kể `edited_at`:** `delete` luôn được nhận trên document còn sống; document đã xoá chỉ nhận `restore`, trong vòng 30 ngày, do người có quyền sửa nó. Xoá cứng chỉ trong Command.
    - **Ngoại lệ `accounts`** (FR-7, theo Money Manager): Tài khoản tiền đã xoá nhận `restore` **không giới hạn thời gian**, do người có quyền sửa nó (Chủ hộ; chủ Quỹ với Tài khoản riêng); không tác vụ dọn nào xoá cứng Tài khoản tiền. Chỉ xoá Hộ hoặc xoá tài khoản (Command) mới xoá cứng. Tài khoản tiền có `purged_at` (Command `purgeAccount`) không nhận `restore` hay lần ghi nào nữa; document ở lại làm xác ghi vì Chuyển khoản cũ cần tên của nó, và `LedgerStore` bỏ Thu/Chi của nó còn sót trong cache.
  - Mỗi batch phải nằm trong giới hạn tra cứu của Rules (tối đa 20 lần `get`/`exists`), nên `LedgerWriter` chia batch theo số tra cứu, không theo mức 500 thao tác.
  - Thay đổi schema chỉ được thêm trường. Thay đổi phá vỡ thì phải nâng `min_write_schema` và `min_app_version` trước khi phát hành.

### AD-13 — Sinh Giao dịch định kỳ

- **Binds:** FR-17, FR-28, FR-53
- **Prevents:** trùng lần lặp khi sửa hoặc xoá Quy tắc; lần đã bỏ qua bị sinh lại; batch kẹt mãi vì một lần đã có.
- **Rule:**
  - Quy tắc có `effective_from` và `version`. Sửa lịch chỉ áp từ `effective_from`; lần lặp đã sinh trước đó giữ nguyên.
  - Lần lặp sinh trên máy theo AD-7, mỗi lần lặp **một batch**, chỉ sau snapshot từ máy chủ của Quy tắc và sổ (AD-21).
  - Ai sinh, ai được ghi là Người tạo:
    - Chỉ máy có quyền tạo đúng Giao dịch đó mới sinh; ví dụ nguồn là `pf:{m}` thì chỉ người giữ `m`.
    - `created_by = rule.created_by`, kèm `generated_by` là người dùng trên máy đã sinh.
  - Sinh tới đâu:
    - mặc định tới hôm nay;
    - Quy tắc ở chế độ "hiện từ đầu Kỳ" thì tới cuối Kỳ hiện tại.
  - "Bỏ qua một lần" là tạo trước xác ghi của lần lặp đó, cùng ID, có `deleted_at`.
  - Rules chỉ cho **tạo** lần lặp khi Quy tắc còn sống, `occurred_on ≥ effective_from`, và `rule_version` khớp. Danh sách sắp tới là phép suy ra.

### AD-14 — Đổi được backend `[ADOPTED]`

- **Binds:** NFR-7
- **Prevents:** khoá chặt vào Firebase; buộc Người dùng đăng nhập lại.
- **Rule:**
  - Firebase Auth là nguồn danh tính lâu dài.
  - Remote Config có `backend_provider` theo Hộ và `min_app_version`.
  - Mọi adapter repository và `LedgerWriter` qua cùng bộ contract test, chạy trên `memory/` và Firestore Emulator.
  - Đổi backend theo quy trình 6 bước ở addendum §4.

### AD-15 — Dữ liệu trên máy và dữ liệu đi ra khỏi máy

- **Binds:** FR-1, FR-2, FR-6, FR-22, FR-27..FR-31, FR-41, FR-49, FR-56, FR-57, FR-61, NFR-8, CR-9
- **Prevents:** dữ liệu kín tới máy người khác qua file, thông báo, báo lỗi hay sao lưu đám mây của Android; dữ liệu Hộ còn trên máy sau khi bị xoá khỏi Hộ.
- **Rule:**
  - File xuất và nhập (Excel, CSV, JSON, PDF, file sao lưu Money Manager `.mmbak`), widget, nhắc cục bộ được tạo **trên máy**, chỉ từ dữ liệu người đó đọc được. JSON dùng tên trường kỹ thuật cố định kèm `schema_version`.
  - File `.mmbak` (SQLite) chỉ được mở **chỉ-đọc** trên máy: Android mở bản sao tạm trong thư mục cache của app và xoá ngay khi đọc xong (kể cả khi lỗi); web mở từ byte trong bộ nhớ. File không bao giờ được tải lên Storage, Functions hay dịch vụ nào; đường dẫn, tên file, nội dung không vào log, báo lỗi hay Analytics (chỉ số đếm và mã lỗi).
  - Thông báo đẩy, Analytics, báo cáo lỗi, `audit_log` không chứa số tiền, ghi chú, tên Tài khoản tiền, Danh mục hay Quỹ, tên Đám tiệc hay dữ liệu Khách mời (AD-30), dữ liệu Ăn uống (tên món, lượng, kcal, cân nặng, chỉ số cơ thể, ghi chú, tên hồ sơ; AD-35).
  - Android:
    - `allowBackup=false` kèm `dataExtractionRules` loại trừ mọi dữ liệu app;
    - `FLAG_SECURE` khi bật khoá app.
  - Khoá app là màn che, **không** phải mã hoá.
  - Khi đăng xuất, bị xoá khỏi Hộ, Hộ bị xoá hoặc xoá tài khoản:
    - dọn cache bằng `terminate` + `clearPersistence`, sau khi outbox của các Hộ khác đã trống;
    - dọn kho widget, huỷ nhắc cục bộ, xoá token push của thiết bị, huỷ topic thông báo chung (AD-29);
    - không bao giờ âm thầm bỏ thay đổi chưa đồng bộ (FR-1).
  - Bản web có lựa chọn "Máy dùng chung" khi đăng nhập: dùng cache bộ nhớ, không ghi offline.
  - App không tự gọi nguồn giá bên ngoài; hàm lấy giá (AD-31) chạy trên máy chủ, không đọc dữ liệu Hộ và không gửi dữ liệu người dùng nào tới nguồn giá.

### AD-16 — Môi trường, vùng, sao lưu

- **Binds:** NFR-2, NFR-4, NFR-9, CR-6, PRD Q7, Q13
- **Prevents:** chọn vùng sai không sửa được; thử nghiệm trên dữ liệu thật; sao lưu giữ dữ liệu đã xoá quá hạn công bố.
- **Rule:**
  - Hai project Firebase: `dev` và `prod`, đều ở **`asia-southeast1`**, gói Blaze và cảnh báo ngân sách **ngay khi tạo project**.
  - Dùng database `(default)` (Storage Rules chỉ đọc được `(default)`). Functions và Storage cùng vùng.
  - Test tự động chạy trên Emulator Suite.
  - Flavor `dev` và `prod`; bản web preview theo nhánh trỏ vào `dev`.
  - Prod có sao lưu Firestore hằng ngày giữ **14 ngày** và PITR 7 ngày (có tính phí).
  - Xoá tài khoản xoá dữ liệu sống ngay. Dữ liệu đã xoá rời khỏi bản sao lưu trong ≤ 14 ngày.
  - Có quy trình khôi phục (restore sang database mới rồi đối soát) được tập dượt trên `dev` trước khi phát hành P1.

### AD-17 — Báo lỗi, quan sát, và thu thập theo đồng ý

- **Binds:** NFR-8, NFR-10, SM-5, CR-1
- **Prevents:** lỗi trên bản web không ai thấy; thu Analytics trước khi người dùng đồng ý; Command lỗi âm thầm.
- **Rule:**
  - Mọi lỗi đi qua interface `ErrorReporter` (đã lọc theo AD-15), gắn một lần ở gốc app cho cả lỗi Flutter và lỗi zone.
  - Android dùng Crashlytics. Web dùng Crashlytics web SDK (đang preview) qua adapter interop; phải kiểm tra khi dựng khung, không dùng được thì thay bằng Sentry.
  - Analytics và báo lỗi **tắt khi khởi động**: thu thập mặc định tắt, không thu Advertising ID. Chỉ bật sau khi có bản ghi đồng ý của mục đích tương ứng (AD-24).
  - Ngoại lệ duy nhất (P3, AD-32, chờ Vuong xác nhận ở PRD Q-ADS-2): SDK AdMob đọc Advertising ID trên app mobile ở Gói Miễn phí, chỉ sau đồng ý CR-1 và chỉ trong adapter quảng cáo. Analytics vẫn không thu Advertising ID.
  - Command ghi log có cấu trúc. Có cảnh báo trên Cloud Monitoring khi Command lỗi hoặc khi chi phí vượt ngân sách.

### AD-18 — Runtime web

- **Binds:** FR-1, FR-21, NFR-1, NFR-11, UX-Q19
- **Prevents:** web mất offline hoặc kẹt bản cũ; trình đọc màn hình phải tự bật; đăng nhập Google hỏng trên Safari; cỡ chữ áp chỗ có chỗ không.
- **Rule:**
  - Host trên **Cloudflare Workers Static Assets**.
  - Một service worker tự viết lo cả cache vỏ app lẫn Web Push (gộp phần FCM: nhắc ghi sổ và thông báo chung, AD-29), gắn phiên bản theo build. Bản mới có hiệu lực ở lần mở sau; `min_app_version` buộc tải lại.
  - Đăng nhập Google trên web bằng **popup**.
  - **Bật semantics ngay khi khởi động trên máy tính.** Trên trình duyệt điện thoại và máy tính bảng thì để tắt (sửa 31/12/2026): cây DOM thứ hai làm cuộn chậm khoảng 2,6 lần, giữ mỗi cú chạm tới 200 ms và có thể làm bàn phím không mở; trình đọc màn hình ở đó bật bằng nút "Enable accessibility" có sẵn của Flutter.
  - Build web bằng `--wasm`: Chrome/Edge chạy bản WebAssembly, trình duyệt khác tự dùng bản JavaScript trong cùng lần build.
  - Cỡ chữ trong app (50–200%; sửa 31/12/2026, trước là từ 100%) áp **một lần ở gốc app** qua `textScaler`.
  - Tuổi của thay đổi chờ cũ nhất (đọc từ outbox, AD-20) dùng cho cảnh báo 24 giờ trên Safari iPhone.

### AD-19 — Ảnh đính kèm

- **Binds:** FR-19, FR-13, NFR-1
- **Prevents:** chặn lưu offline vì ảnh; service tải ảnh ghi đè bản sửa Giao dịch của người khác; ảnh của Tài khoản riêng nằm chỗ người khác đọc được.
- **Rule:**
  - Mỗi ảnh là một document đi kèm `attachments/{id}` (`transaction_id`, `status: pending_upload | uploaded`, đường dẫn), nằm cùng vùng với Giao dịch.
  - Service tải lên chỉ ghi document này, không bao giờ ghi document Giao dịch.
  - Đường dẫn Storage theo vùng: `households/{hid}/attachments/…` hoặc `households/{hid}/private/{membership_id}/attachments/…`.
  - Storage Rules kiểm tra thành viên qua Firestore (tối đa 2 lần đọc document mỗi rule).

### AD-20 — LedgerWriter: cổng ghi duy nhất và outbox trên máy

- **Binds:** mọi tính năng ghi sổ: form, sao chép, sửa hàng loạt, nhập, định kỳ, ghim, ảnh, widget
- **Prevents:** mapper riêng của một tính năng làm mất trường; ghi bị Rules từ chối biến mất không ai biết; bản ghi đi kèm và bí danh mỗi nơi làm một kiểu.
- **Rule:**
  - Port `LedgerWriter` trong `domain/`; adapter của nó là **nơi duy nhất** dựng DTO để ghi các collection sổ. Mỗi collection có đúng một DTO, và DTO giữ lại các trường nó không biết để ghi trả nguyên vẹn.
  - `LedgerWriter` lo:
    - chọn vùng và đặt lại bí danh (AD-4);
    - bản ghi đi kèm và Lịch sử sửa (AD-8);
    - các trường của AD-12;
    - chia batch theo giới hạn tra cứu của Rules (AD-12) mà không tách bản ghi chính khỏi bản ghi đi kèm.
  - Mỗi batch được ghi vào **outbox trên máy** (theo Hộ), ngoài cache Firestore, cho tới khi được xác nhận. Mỗi batch có một `write_id` (AD-12).
  - **Outbox và hàng đợi ghi của Firestore:**
    - Firestore SDK là bên **gửi và gửi lại**. Outbox không gửi lại khi cache Firestore còn nguyên, kể cả sau khi tắt mở app, vì SDK tự gửi tiếp các lần ghi đang chờ.
    - Outbox chỉ gửi lại khi các lần ghi đang chờ của SDK đã mất: cache bị dọn (mốc đồng bộ về 0, AD-15/AD-21) hoặc web không bật được persistence. Gửi lại dùng nguyên ID, `write_id` và `edited_at`; Rules nhận lần gửi lại (AD-12).
    - **Xác nhận:** (1) `commit()` trả về thành công; hoặc (2) sau khi mở lại app, khi SDK không còn ghi chờ (`waitForPendingWrites`) và listener đã có snapshot từ máy chủ, batch được coi là đã lên nếu máy chủ có dấu của nó: `create` → document tồn tại; `delete` → document có `deleted_at`; thao tác khác → có mục Lịch sử sửa ID `(primary_id, history:{write_id})` hoặc document mang đúng `write_id`. Không có dấu → batch bị từ chối.
    - **Phân loại lý do từ chối** (Firestore chỉ trả `permission-denied`, hoặc không trả gì sau khi mở lại app): máy đọc trạng thái máy chủ theo thứ tự — membership không còn `active` hoặc mất quyền ghi → *mất quyền*; `config/app.min_write_schema` > `schema_version` của batch → *schema cũ*; document đích có `deleted_at` (và thao tác không phải `restore`) → *đã bị xoá*; `edited_at` của batch > giờ máy chủ ước lượng + 5 phút → *lệch giờ*; `edited_at` trên máy chủ ≥ của batch → *bản sửa cũ hơn*; còn lại → *không rõ lý do*.
    - Batch bị từ chối không gửi lại; nó chuyển sang danh sách "Không đồng bộ được" để người dùng xem lại, sao chép hoặc xuất. Bản *bản sửa cũ hơn* được ghi vào Lịch sử sửa thành `rejected_version`.
    - **Bản đã nhận nhưng bị ghi đè:** outbox giữ biên nhận của batch đã xác nhận (ID document, `edited_at`, `server_updated_at`) 30 ngày. Khi listener nhận bản sửa của người khác lên document đó có `edited_at` muộn hơn bản của mình nhưng sớm hơn `server_updated_at` của bản mình (hai người sửa cùng lúc), bản của mình là bản thua: báo cho người dùng (UX-DR255); bản đó vẫn nằm trong Lịch sử sửa (mục `after` của chính lần sửa), không cần ghi thêm.
    - Khi rời Hộ, outbox của Hộ đó được đưa cho người dùng xuất hoặc bỏ, không âm thầm xoá.
  - Outbox cung cấp số thay đổi chờ đồng bộ và tuổi của thay đổi cũ nhất cho giao diện.

### AD-21 — Giao thức đồng bộ

- **Binds:** FR-20, NFR-1, NFR-2, NFR-4, SM-5
- **Prevents:** mốc nhảy qua một commit chưa nhận được, làm các máy lệch vĩnh viễn; ghi offline của chính mình không hiện; tác vụ nền chạy trên dữ liệu chưa đủ hoặc chạy hai lần.
- **Rule:**
  - Listener delta lọc theo `server_updated_at ≥ mốc` (không bao giờ dùng `updated_at` hay `edited_at`), rồi khử trùng theo `(id, server_updated_at)`.
  - Chỉ đẩy mốc từ snapshot có `!isFromCache && !hasPendingWrites`.
  - Mốc lưu cùng chỗ với cache và được đặt lại về 0 mỗi khi cache bị dọn (AD-15).
  - Có đối soát định kỳ theo collection (đếm hoặc băm), tự kéo lại khi lệch.
  - SDK giao lại **mọi** document của listener ở mỗi thay đổi, nên listener phải hẹp (thêm 30/12/2026):
    - listener đã đồng bộ mà có hơn 200 document thì mở lại từ `mốc − 10 giây` (lùi 10 giây để không sót lần ghi đóng dấu trước mốc nhưng lưu sau mốc);
    - lần nhập file và hoàn tác nhập giữ `LedgerStore.holdSource()` suốt lúc ghi: listener của Giao dịch, Lịch sử sửa, `transfer_sides` và Khách mời tạm dừng, bản lạc quan vẫn hiện; xong thì nghe lại từ `mốc − 10 giây`. Bỏ đi thì thời gian nhập tăng theo bình phương số dòng.
  - `LedgerStore` nhận cả bản lạc quan từ `LedgerWriter`. Contract test bắt buộc: "ghi offline → hiện ngay ở Sổ".
  - Tác vụ nền (sinh định kỳ, ghim `pf:`, tải ảnh, dọn) chỉ chạy sau khi listener liên quan có snapshot từ máy chủ, dưới **một khoá cho mỗi máy** (Web Locks trên web).

### AD-22 — Đổi vùng của một Giao dịch

- **Binds:** FR-13, FR-14, FR-52
- **Prevents:** xác ghi ở sổ chung còn nguyên nội dung một khoản nay đã riêng tư; khôi phục xác ghi làm Giao dịch tồn tại ở cả hai vùng, số dư đếm đôi.
- **Rule:**
  - Sửa làm Giao dịch đổi vùng (chung ⇄ riêng) thì `LedgerWriter` thực hiện như sau:
    - ghi bản ở vùng đích, **giữ ID**: `create` nếu chưa có, hoặc `move_in` đè lên xác ghi `moved` của chính ID đó (trường hợp đổi vùng lần nữa);
    - biến bản cũ thành xác ghi **đã xoá sạch** (`write_op = move_out`; chỉ còn `id`, `moved: true`, `deleted_at`, các trường bất biến và trường của AD-12); xác ghi loại này không `restore` được;
    - chuyển bản ghi đi kèm (phí, document ảnh) theo vùng đích. Tệp ảnh trên Storage được service tải ảnh chép sang đường dẫn của vùng đích rồi xoá bản cũ; trong lúc đó document ảnh ở trạng thái `pending_move`.
  - Lịch sử sửa cũ ở lại vùng cũ; lịch sử từ lúc đổi vùng nằm ở vùng mới.
  - Adapter khử trùng theo ID và ưu tiên bản còn sống.

### AD-23 — Thành viên

- **Binds:** FR-3..FR-6, FR-13, FR-31, FR-47
- **Prevents:** hai nơi giữ quyền Chủ hộ; người cũ vào lại lấy lại Quỹ đã kết thúc; người khác không biết ai nhận được Chuyển khoản vào Tài khoản riêng.
- **Rule:**
  - `members/{uid}` có:
    - `status: active | left | removed`, `membership_id`, `role`, `write_locked`, `is_child`: chỉ Command ghi;
    - `display_name`, `accepts_private_transfers`, `private_receiving_currency`: chính Thành viên tự ghi, Rules giới hạn theo từng trường.
  - `display_name` giữ lại sau khi rời. Xoá tài khoản thì Command đổi thành "Thành viên cũ".
  - Vào lại Hộ luôn tạo `membership_id` mới.

### AD-24 — Bằng chứng đồng ý và nhật ký quản trị

- **Binds:** CR-1, CR-5, CR-7, CR-8, FR-42, FR-47
- **Prevents:** bằng chứng đồng ý sửa được từ app nên mất giá trị; thao tác quản trị không truy vết được.
- **Rule:**
  - Đồng ý ghi qua Command `recordConsent` vào `consents/{id}` (collection gốc, chỉ máy chủ ghi). Nội dung: `uid`, `purpose`, `policy_version`, `locale`, `accepted`, giờ máy chủ, nền tảng và phiên bản app.
  - Mỗi mục đích một bản ghi: xử lý cốt lõi (bắt buộc), Analytics, báo lỗi, AI (P3), đồng ý của cha mẹ (P2), MCP, dữ liệu sức khoẻ Ăn uống (`nutrition`, `nutrition_profile`; AD-35, CR-12). Quảng cáo (P3, AD-32) không có mục đích riêng: chỉ tải sau đồng ý xử lý cốt lõi và luôn không cá nhân hoá (bản web: đồng ý cốt lõi với điều khoản phiên bản 2 trở lên, có nêu mã AdSense); mục đích `ads_personalization` chỉ thêm khi Vuong mở quảng cáo cá nhân hoá (PRD Q-ADS-1).
  - Rút lại đồng ý là một bản ghi mới. Phiên bản điều khoản tăng thì use case chặn ghi cho tới khi người dùng đồng ý lại.
  - `audit_log` theo AD-5.

### AD-25 — Nhập file và thao tác hàng loạt

- **Binds:** FR-30, FR-52, FR-57, FR-65, FR-78
- **Prevents:** nhập lại tạo trùng; nhập dở không biết dừng ở đâu; vượt giới hạn batch; hàng đợi ghi khổng lồ offline.
- **Rule:**
  - Nhập file và sửa hàng loạt trên 100 Giao dịch đều **cần mạng**.
  - Dòng nhập có ID theo AD-7 và chỉ-cho-tạo, nên nhập lại hoặc chạy tiếp sau khi dừng giữa chừng không tạo trùng.
  - Mọi bản ghi của một lần nhập mang `import_batch_id` để hoàn tác.
  - Nhập file sao lưu Money Manager (Story 9.5): bộ đọc SQLite nằm ở `lib/data/import_export/` (chỉ nó import `sqlite3`), trả về bản ghi Dart thuần của `domain/import_export/`; mọi ánh xạ (tiền tệ, nhóm, Tài khoản tiền, Danh mục, ghép cặp Chuyển khoản, phí, Tag, cài đặt) là hàm thuần trong `domain/`, rồi đi chung bộ máy ghi của Story 9.1. Phí là bản ghi đi kèm theo AD-7 `(primary_id, fee)`.
  - Chia batch theo AD-20.

### AD-26 — Máy chủ MCP cho AI bên ngoài

- **Binds:** FR-58, FR-59, FR-60
- **Prevents:** AI ghi thẳng vào sổ, vượt `LedgerWriter`; lộ Tài khoản riêng người khác qua công cụ đọc; token lộ là lộ cả Hộ mãi mãi; kết nối còn sống sau khi người dùng rời Hộ; nghiệp vụ sổ bị viết lại bằng TypeScript.
- **Rule:**
  - Endpoint: HTTP function `mcp` (Cloud Functions v2, `asia-southeast1`), MCP Streamable HTTP **không giữ phiên**: mỗi request tạo `McpServer` + transport mới, trả JSON. Thư viện `@modelcontextprotocol/sdk` (§Stack).
  - Function này **không** bật App Check (client ngoài không có token App Check); mọi kiểm quyền nằm trong code của nó và có test trên Emulator. Không CORS cho trình duyệt.
  - **Xác thực giai đoạn 1:** `Authorization: Bearer om_pat_<256 bit ngẫu nhiên, base64url>`. Lưu ở `mcp_tokens/{token_id}` (chỉ máy chủ): HMAC-SHA256 của token với `MCP_TOKEN_PEPPER` (Secret Manager), `uid`, `hid`, `membership_id`, `label`, `client_name`, `created_at`, `expires_at`, `last_used_at`, `revoked_at`. So sánh thời gian hằng. Token chỉ hiện một lần; không bao giờ nằm trong URL, log hay `audit_log`.
  - **Xác thực giai đoạn 2:** OAuth 2.1 theo đặc tả MCP bằng `mcpAuthRouter` của SDK (metadata RFC 8414 và RFC 9728, đăng ký client tự động RFC 7591, `/authorize`, `/token`, `/revoke`, PKCE S256 bắt buộc) với một `OAuthServerProvider` tự viết lưu ở Firestore: `mcp_oauth_clients`, `mcp_oauth_requests` (yêu cầu cho phép đang chờ, 10 phút), `mcp_oauth_codes` (băm, 10 phút, dùng một lần), `mcp_oauth_grants` (chỉ máy chủ). `/authorize` chuyển trình duyệt sang S43 (route của bản web) với ID yêu cầu; người dùng đăng nhập Firebase Auth, chọn Hộ, bấm Cho phép → Command `approveMcpAuthorization` (callable, App Check như thường) tạo code và trả URL chuyển về `redirect_uri` đã đăng ký (khớp chính xác). Access token và refresh token là chuỗi ngẫu nhiên **mờ** (không JWT, không khoá ký), lưu dạng HMAC như token cá nhân: access 1 giờ, refresh 30 ngày, xoay vòng mỗi lần dùng; refresh token cũ bị dùng lại → thu hồi cả grant. Scope `ledger:read`, `ledger:propose`. Một grant gắn với một lần làm Thành viên như token; mỗi request đi qua cùng phần kiểm Thành viên. Endpoint dùng URL `*.run.app` của function gen2 (function giữ cả origin, nên đặt được `/.well-known/…` ở gốc) `[ASSUMPTION: kiểm ở Story 14.5]`.
  - **Mỗi request** kiểm lại từ đầu: token/grant còn hạn, chưa thu hồi; `members/{uid}` của Hộ còn `active` và đúng `membership_id`; Hộ chưa xoá; `users/{uid}` không có xác ghi xoá; `settings/integrations.mcp_enabled` của Hộ và `config/app.mcp_enabled` đang bật. Vai trò đọc lại mỗi lần, không lưu trong token.
  - **Công cụ:** `list_accounts`, `list_categories`, `list_transactions(from, to, cursor, filter)`, `propose_transaction`, `propose_edit`, `propose_delete`. Người xem và Người ghi tạm khoá chỉ có ba công cụ đầu. Công cụ Ăn uống (`list_foods`, `list_meal_profiles`, `list_meal_plan`, `propose_meal_plan`) theo AD-36.
  - **Đọc** bằng Admin SDK: sổ chung của Hộ và **chỉ** vùng riêng `private/{membership_id}` của chính kết nối. Phía Chuyển khoản mang bí danh `pf:` của người khác trả về nhãn "Tài khoản riêng của <tên Thành viên>" (AD-4), không bao giờ đọc vùng riêng người khác. Bỏ bản ghi có `deleted_at`, mục Lịch sử sửa, bản ghi hệ thống. Không tính Số dư hay tổng (AD-11). Tiền trả dạng số nguyên đơn vị nhỏ + mã ISO 4217 (AD-10); ngày theo `occurred_on` (AD-9).
  - **Ghi:** công cụ `propose_*` **chỉ** tạo document đề xuất ở `households/{hid}/private/{membership_id}/proposals/{id}` (ID UUID v7, AD-7): `action` (`create|edit|delete`), `target_id`, `base_edited_at`, `payload` (tập con hình dạng AD-8), `client_name`, `token_id`, `created_at`, `expires_at`, `status` (`pending|confirmed|dismissed|expired`), `resolved_at`. Máy chủ kiểm trước khi tạo: ID tham chiếu tồn tại và Thành viên được dùng, số tiền là số nguyên khác 0, tiền tệ của Tài khoản tiền, Danh mục đúng loại Thu/Chi, Chuyển khoản không có Danh mục, Giao dịch đích sửa/xoá được theo FR-5/FR-13. Máy chủ **không bao giờ** ghi vào `transactions` hay vùng riêng ngoài `proposals`.
  - **Áp dụng:** chỉ app, qua use case xác nhận → `LedgerWriter` (AD-20), đúng quyền của người xác nhận. Thêm mới mang `origin: ai` (AD-8) và `proposal_id`; sửa/xoá ghi `via: ai` vào mục Lịch sử sửa. `base_edited_at` khác `edited_at` hiện tại → app bắt xem lại trước khi xác nhận. App chỉ được đổi `status`, `resolved_at` của đề xuất (Rules).
  - **Thu hồi:** Command `revokeMcpToken`; `removeMember`, `leaveHousehold`, `deleteAccount`, `deleteHousehold` đặt `revoked_at` cho mọi token và grant liên quan trong cùng job. Đề xuất hết hạn dọn bằng job theo lịch.
  - **Giới hạn:** tần suất theo token (mặc định 60 lần gọi/phút, đếm ở Firestore); tối đa 5 token còn hiệu lực mỗi lần làm Thành viên; tối đa 100 đề xuất `pending`; `list_transactions` tối đa 366 ngày và 500 dòng mỗi trang. Giá trị chỉnh ở `config/app` (FR-36).
  - **Quan sát:** mỗi lần gọi một log có cấu trúc (`token_id`, công cụ, số dòng, kết quả, thời gian); tạo/thu hồi token và mỗi đề xuất ghi một dòng `audit_log` (AD-5). Không số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ.
  - **Test:** chỉ trên Emulator: test handler qua client của SDK trên HTTP, test Rules cho `mcp_tokens`, `proposals`, `settings/integrations`, test riêng cho Tài khoản riêng người khác và cho Thành viên đã rời.

### AD-27 — Xoá Danh mục bằng tham chiếu chuyển

- **Binds:** FR-12, FR-13, FR-14, FR-15, FR-16, FR-17, FR-24..FR-27, FR-31, FR-58, FR-59
- **Prevents:** báo cáo sai sau khi xoá Danh mục; Chủ hộ phải đọc hay ghi vùng riêng của người khác để xoá một Danh mục; ghi lại hàng nghìn Giao dịch (vượt giới hạn batch, cần mạng, Lịch sử sửa phình) chỉ để đổi Danh mục; Giao dịch ghi offline vào Danh mục đã xoá thành mồ côi.
- **Rule:**
  - **Xoá** là xoá mềm qua `LedgerWriter` (`write_op = delete`, AD-12), chỉ Chủ hộ, chạy được offline, **một** batch nhỏ: Danh mục đó cộng các Danh mục con của nó. Mỗi document đã xoá mang `replaced_by`: ID Danh mục nhận, hoặc null khi xoá không chuyển (không có Giao dịch Chủ hộ thấy). **Không** ghi lại Giao dịch, Mẫu, quy tắc định kỳ, Ngân sách nào, và không có Command.
  - **Giải khi đọc:** hàm domain thuần `effectiveCategoryId(categoryId, categoriesById)` đi theo chuỗi `replaced_by` của các Danh mục đã xoá (tối đa 10 bước, gặp vòng hay thiếu thì dừng ở Danh mục cuối đọc được). `LedgerStore` áp hàm này **một lần** khi dựng entity cho mọi thứ mang `category_id` (Giao dịch kể cả phí và Giao dịch trong Thùng rác, Mẫu, quy tắc định kỳ, Trả góp, đề xuất AI), giữ thêm `storedCategoryId` cho Lịch sử sửa. Vì vậy sổ, báo cáo, tìm và lọc, file xuất, Ngân sách, sinh lần lặp và ghi từ Mẫu chỉ thấy Danh mục hiệu lực, không phải tự giải. Ngân sách có `category_id` là Danh mục đã xoá thì bị bỏ khỏi danh sách (không gộp vào Ngân sách của Danh mục nhận).
  - Vùng riêng của mỗi người được giải bởi chính `LedgerStore` của người đó; không ai đọc hay ghi vùng riêng của người khác (AD-3). Danh mục đã xoá với `replaced_by = null` mà vẫn còn Giao dịch trỏ tới (Giao dịch trong Tài khoản riêng người khác, hoặc ghi offline rồi mới đồng bộ) vẫn hiện tên của xác ghi kèm "(đã xoá)" và vẫn được tính trong báo cáo dưới tên đó, như Danh mục đã ẩn.
  - **Sửa dần:** khi một Giao dịch, Mẫu hay quy tắc định kỳ được sửa vì lý do khác, `LedgerWriter` ghi `category_id` hiệu lực; không có tác vụ nền ghi lại hàng loạt.
  - Bộ chọn Danh mục và Danh mục nhận chỉ có Danh mục chưa xoá, chưa ẩn, cùng `kind`; Danh mục nhận không là chính nó hay con của nó. Danh mục hệ thống (`adjustment-category:{kind}`) không xoá được.
  - **Hoàn tác:** `restore` (AD-12) trên cùng các document của batch xoá, xoá `replaced_by` về null; vì Giao dịch không bị ghi, mọi thứ trở lại như cũ. App chỉ cho Hoàn tác ngay sau khi xoá.
  - **Rules** (có test) cho `categories`: `replaced_by` chỉ được đặt trong `delete` (null, hoặc ID của Danh mục chưa xoá cùng `kind`, khác chính nó, kiểm bằng `getAfter`, tốn 1 lần tra cứu mỗi document), bất biến trên xác ghi, và `restore` phải đặt lại null. Rules không kiểm Giao dịch có trỏ tới Danh mục còn sống hay không, nên Giao dịch ghi offline vào Danh mục vừa bị xoá vẫn lên máy chủ và được giải như trên.
  - Mã phía máy chủ đọc Danh mục (MCP, AD-26) dùng cùng quy tắc giải: `list_categories` không trả Danh mục đã xoá; `list_transactions` trả `category_id` hiệu lực; `propose_*` từ chối Danh mục đã xoá.

### AD-28 — Lối vào ghi nhanh từ ngoài app

- **Binds:** FR-2, FR-5, FR-13, FR-21, FR-22, FR-56
- **Prevents:** mỗi bề mặt (widget, nhắc, thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app, `shortcuts` của bản web) tự mở form theo một kiểu; bề mặt ngoài app ghi thẳng vào sổ; Người xem hay người chưa đăng nhập vào được form; form hiện trước màn khoá; dữ liệu sổ lọt ra thanh thông báo hay launcher.
- **Rule:**
  - Mọi bề mặt ngoài app chỉ mang **một location của router**: `/transaction/new/<expense|income|transfer>`, tuỳ chọn `?template=<id>` (chỉ widget ghi nhanh, Mẫu người đó thấy) và `source=<widget|reminder|notification|tile|shortcut|pwa>`. Không mang số tiền, ghi chú hay ID nào khác.
  - Cách chuyển location vào app: `type` của `quick_actions` và payload/ID nút của `flutter_local_notifications` chính là location; mã Kotlin (widget, ô Cài đặt nhanh, receiver khởi động lại) mở `MainActivity` bằng **intent tường minh** mang location, không khai scheme công khai mới; bản web dùng location làm `url` trong `web/manifest.json`. Cách Flutter nhận intent (deep link của engine hay method channel) chọn ở Story 12.2.
  - Một hàm duy nhất trong `lib/app/` kiểm location theo danh sách cho phép trên (sai thì về Sổ), rồi đi qua `redirect` của router (`lib/app/router.dart`), nơi duy nhất áp cổng: chưa đăng nhập → S1, chưa đồng ý → S2, chưa có Hộ → S3, Người xem hoặc Người ghi tạm khoá → Home + thông báo. Khoá app (FR-2) là lớp S6 phủ lên form, nên form chỉ hiện sau khi mở khoá.
  - Bề mặt ngoài app chỉ hiện nhãn cố định theo ngôn ngữ app; nhãn cho mã native được app ghi vào kho trên máy (cùng kho widget, AD-15) cùng cờ "được ghi" (đã đăng nhập, có Hộ, Vai trò được ghi). Kho này bị dọn khi đăng xuất, rời Hộ, bị xoá khỏi Hộ, xoá tài khoản; lúc đó app gỡ thông báo ghi nhanh và lối tắt động.
  - Thông báo ghi nhanh không phải foreground service (không có việc nền); kênh riêng mức thấp. Receiver `BOOT_COMPLETED`/`MY_PACKAGE_REPLACED` chỉ đọc cờ và nhãn trong kho trên máy để hiện lại thông báo.
  - Test: unit test cho danh sách cho phép và từng cổng của `redirect`; phần native kiểm tay trên máy Android thật (CI không có Android).
  - Thông báo chung (AD-29) là lối vào ngoài app thứ hai nhưng **không** mở form: nó có danh sách cho phép riêng, đặt cạnh hàm của AD-28 trong `lib/app/`, và đi qua cùng `redirect`.

### AD-29 — Thông báo chung từ OurMoney (FCM topic + banner Remote Config)

- **Binds:** FR-61, FR-33 (route ưu đãi, P3), FR-36, FR-56 (luồng quyền), FR-21
- **Prevents:** dựng máy chủ hay Command chỉ để gửi tin cho mọi người; thông báo mở URL ngoài app hay một màn tuỳ ý; nội dung từ xa chạy như HTML; tin của `dev` tới người dùng thật; banner tự tạo token màu riêng; RevenueCat lọt ra ngoài `services/impl/`.
- **Rule:**
  - **Đẩy:** topic FCM theo Ngôn ngữ giao diện, `announcements_vi` và `announcements_en`; mỗi thiết bị đăng ký đúng một topic, đổi ngôn ngữ thì đổi topic. Topic nằm trong project Firebase của flavor nên `dev` và `prod` tách sẵn. Chủ sản phẩm soạn và hẹn giờ trên Firebase Console › Messaging; không Command nào gửi thông báo chung.
  - Android: `firebase_messaging` `subscribeToTopic` / `unsubscribeFromTopic` ngay trên máy (không cần quyền thông báo để đăng ký). Kênh `announcements` ("Thông báo chung"), riêng với kênh nhắc và "Ghi nhanh"; `AndroidManifest.xml` đặt `com.google.firebase.messaging.default_notification_channel_id` = `announcements`. Tin tới khi app đang mở được hiện lại bằng `flutter_local_notifications` trên cùng kênh.
  - Web: SDK JS không đăng ký topic được, nên Command `setAnnouncementTopic` (`deviceId`, `enabled`, `language`) đọc token Web Push từ `users/{uid}/devices/{deviceId}` **của chính người gọi** và gọi Admin SDK; không bao giờ nhận token từ client. Token đổi thì gọi lại. Service worker của AD-18 hiện tin và, khi chạm, chỉ mở đường dẫn **cùng origin**.
  - Cài đặt "Thông báo từ OurMoney" theo thiết bị, mặc định bật: Android lưu trên máy, web lưu `announcements_enabled` ở `users/{uid}/devices/{deviceId}`. Token Web Push được giữ khi nhắc ghi sổ **hoặc** thông báo chung cần nó. Đăng xuất, xoá tài khoản: huỷ topic (AD-15).
  - **Banner:** khoá Remote Config đọc qua `FeatureFlags` (có mặc định đóng gói, có trong `remoteconfig.template.json`): `announcement_id` (trống = không banner; `[a-z0-9_-]{1,40}`), `announcement_title_vi|_en` (≤ 60 ký tự), `announcement_body_vi|_en` (≤ 160), `announcement_cta_label_vi|_en` (≤ 24, tuỳ chọn), `announcement_route`, `announcement_start`, `announcement_end` (ISO 8601 có múi giờ, tuỳ chọn), `announcement_audience` (`all` · `free` · `paid`, mặc định `all`). Bộ `_en` trống → dùng bộ `_vi`. Giá trị sai → không banner (route sai chỉ ẩn nút). Văn bản là chữ thường: không HTML, Markdown hay link tự động.
  - Đã ẩn: danh sách `announcement_id` theo thiết bị, trên máy; không đồng bộ. Nhóm nhận đọc Gói của Hộ đang mở qua port Gói (P1–P2 luôn Miễn phí, như `ThemeEntitlement`).
  - **Danh sách cho phép** (đẩy: custom data `route`; banner: `announcement_route`): `/home`, `/book`, `/reports`, `/accounts`, `/plan` với tuỳ chọn `offering=<id>` (`[A-Za-z0-9_-]{1,64}`). Thiếu, lạ, có scheme, host hay query khác → `/home`. Một hàm duy nhất trong `lib/app/` kiểm, rồi qua `redirect` của router (cổng như AD-28: S1, S2, S3, S6 phủ). `/plan` chưa có màn (trước P3, FR-33) → `/home`.
  - **Flash sale:** `offering` là mã offering của RevenueCat, chuyển nguyên cho màn Gói; chỉ adapter trong `services/impl/` dùng nó với SDK RevenueCat (AD-1). Offering không có → offering mặc định.
  - Dữ liệu đi ra: nội dung giống nhau cho mọi người nhận, không có dữ liệu sổ (AD-15). Analytics (sau đồng ý, AD-17): `announcement_banner_shown`, `announcement_banner_dismissed`, `announcement_cta_tapped`, `announcement_push_opened`, chỉ một tham số `announcement_id`.
  - Test: unit test cho danh sách cho phép, đọc và kiểm khoá Remote Config, quyết định hiện banner (đồng hồ giả), dịch vụ topic qua messaging giả; Command trên Emulator với messaging Admin giả. Không test nào gọi FCM, Remote Config hay RevenueCat thật.

### AD-30 — Đám tiệc, Khách mời và liên kết Giao dịch

- **Binds:** FR-62, FR-63, FR-64, FR-65; FR-13, FR-24, FR-25, FR-31, FR-66
- **Prevents:** mỗi Khách mời thành một Giao dịch làm Sổ và Báo cáo ngập hàng trăm dòng; tổng Đám tiệc lưu cứng lệch khỏi Giao dịch; Đám tiệc thành một "loại" Giao dịch mới; xoá Đám tiệc phải ghi lại hàng trăm Giao dịch hay Khách mời; tên khách, Tiền mừng lọt ra Analytics hay log; người khác thấy khoản Chi gắn Đám tiệc trả từ Tài khoản riêng.
- **Rule:**
  - Hai collection sổ mới ở **sổ chung**, ghi qua `LedgerWriter` (AD-20) với đủ trường AD-12, xoá mềm, ghi được offline, đồng bộ theo AD-21:
    - `households/{hid}/events/{id}` (UUID v7): `event_type` (khoá cố định `wedding | engagement | birthday | first_month | housewarming | funeral | other`), `event_type_label` (chuỗi ≤ 40, chỉ khi người dùng gõ loại mới, đi với `other`), `name` (≤ 80), `starts_on`, `ends_on?` (`YYYY-MM-DD`, AD-9), `venue` (≤ 200), `vendor_notes` (≤ 1000), `notes` (≤ 1000), `budget_amount?` + `currency` (số nguyên đơn vị nhỏ, AD-10; tiền tệ là Tiền chính lúc tạo), `budget_items` (mảng ≤ 50 phần tử `{id, label ≤ 80, category_id?, amount}`), `status` (`planned | done`). Không dùng tên trường `kind` (bất biến theo AD-12 và dành cho Giao dịch).
    - `households/{hid}/event_guests/{id}` (UUID v7; UUID v5 khi nhập file, AD-7): `event_id`, `name` (≤ 100), `relation` (≤ 40), `gift_amount` (số nguyên ≥ 0) + `currency` (Tiền chính), `companions` (0–99), `attendance` (`yes | no | unknown`), `gift_via?` (`cash | transfer`), `gift_in_kind?` (≤ 200; quà hiện vật hay vàng **chỉ ghi chú**, không tính vào tổng nào), `note` (≤ 500), `import_batch_id?`; từ Epic 16 thêm `gift_gold_amount?` + `gift_gold_currency?` (vàng theo số lượng, AD-31). Collection phẳng theo Hộ (như `installment_plans`), không phải sub-collection của Đám tiệc, để một listener delta phủ cả Hộ.
  - **Liên kết Giao dịch:** trường tuỳ chọn `event_id` trên Thu/Chi ở **cả hai vùng** (AD-3); thêm trường theo AD-12, không đổi `kind` hay `origin` (AD-8). Chuyển khoản và phí (`fee_of`) không có `event_id`. Mẫu, quy tắc định kỳ, đề xuất AI chưa mang `event_id` ở P1.
  - **Không bản ghi đi kèm, không ghi lan:** Khách mời và Giao dịch gắn Đám tiệc **không** là bản ghi đi kèm của Đám tiệc (AD-8). Xoá, khôi phục Đám tiệc là một batch một document; Khách mời của Đám tiệc đã xoá bị ẩn khi đọc; Giao dịch giữ nguyên `event_id` và hiện nhãn "<tên> (đã xoá)", như cách AD-27 giải Danh mục đã xoá. Không tác vụ nào ghi lại Giao dịch hay Khách mời vì Đám tiệc đổi.
  - **Danh sách gợi ý là phép suy ra:** loại tự thêm và quan hệ tự thêm suy ra từ `events.event_type_label` và `event_guests.relation` của Hộ cộng danh sách cố định trong app (như Tag, AD-8). Không có collection danh sách riêng.
  - **Tiền mừng vào sổ:** mỗi Khách mời không sinh Giao dịch. Tiền mừng vào Số dư bằng Thu thường có `event_id` (thường vài khoản, mỗi Tài khoản tiền một khoản). Mọi con số của Đám tiệc (đã chi, Tiền mừng đã ghi sổ, tổng theo danh sách Khách mời, chênh lệch, Thu, Chi và Tổng = Thu − Chi, số người dự, Ngân sách so với thực chi theo `budget_items.category_id`, phân bổ theo Danh mục và quan hệ) là **hàm thuần trong `domain/events/`** nhận entity từ `LedgerStore`, đi qua `ledgerVisibility` / `balanceContribution` (AD-11) và hàm quy đổi của `domain/money/` (AD-10). Không lưu tổng nào.
  - **Riêng tư:** Giao dịch có `event_id` trong vùng riêng chỉ chủ vùng thấy (AD-3); tổng của Đám tiệc với người khác không gồm nó và luôn kèm chú thích "Không gồm Tài khoản riêng của người khác". Đám tiệc và Khách mời luôn ở sổ chung; chưa có Đám tiệc riêng tư ở P1.
  - **Rules** (có test cho từng điều kiện, AD-6):
    - `events`, `event_guests`: đọc như sổ chung; tạo, sửa, xoá, khôi phục bởi Thành viên được ghi (Chủ hộ, Người ghi không tạm khoá); kiểm kiểu và độ dài từng trường, enum, số tiền là số nguyên, `budget_items` ≤ 50, cùng giao thức AD-12.
    - `event_guests.event_id` và `transactions.event_id` là chuỗi ≤ 36 hoặc null; Rules **không** tra Đám tiệc còn sống (không tốn lần `get`; ghi offline vào Đám tiệc vừa bị xoá vẫn lên máy chủ và được giải như trên). `event_id` khác null chỉ khi `kind ∈ {income, expense}` và không có `fee_of`.
  - **Nhập, xuất:** nhập Khách mời và Chi phí từ Excel dùng bộ máy của AD-25 (cần mạng, UUID v5 `(hid, "event:" + event_id + ":guests|costs", dấu vân tay dòng)`, chỉ-cho-tạo, `import_batch_id`, hoàn tác), đọc `.xlsx` trên máy (AD-15); dòng Chi phí là Chi qua `LedgerWriter`. File mẫu và file xuất một Đám tiệc dựng trên máy bằng bộ ghi `.xlsx` sẵn có (thêm danh sách chọn `dataValidation` và sheet danh sách ẩn), chỉ từ dữ liệu người đó đọc được. JSON xuất đầy đủ (FR-31) có `events`, `event_guests` và `event_id`.
  - **Dữ liệu đi ra:** Analytics, log, báo cáo lỗi, `audit_log`, thông báo không chứa `name`, `venue`, `vendor_notes`, `notes` của Đám tiệc, cũng không chứa tên, quan hệ, ghi chú, Tiền mừng của Khách mời (AD-15).
  - **Máy chủ:** không có Command mới. `deleteHousehold` đã `recursiveDelete` cả cây Hộ nên xoá luôn hai collection mới (thêm assert vào test sẵn có). MCP (AD-26) chưa đọc Đám tiệc ở P1; `list_transactions` trả `event_id` như mọi trường khác.

### AD-31 — Vàng là tiền tệ hàng hoá; giá vàng và tỷ giá lấy tự động chỉ là gợi ý

- **Binds:** FR-66, FR-67, FR-68; FR-7, FR-8, FR-10, FR-11, FR-13, FR-14, FR-24, FR-31, FR-57, FR-64
- **Prevents:** số lượng vàng lưu bằng `double` hay bằng một trường số lượng riêng mà Chuyển khoản, quy đổi, báo cáo, nhập/xuất không biết; mỗi màn tự đổi chỉ ↔ lượng ↔ gram; giá lấy từ mạng tự ghi đè tỷ giá của Hộ hay sửa Giao dịch cũ; app tự gọi trang giá bên ngoài (khoá API trong app, CORS trên web, lộ IP người dùng, mỗi máy một giá); nguồn giá hỏng hay trả số sai làm sai giá trị tài sản cả Hộ; giá cũ trông như giá mới.
- **Rule:**
  - **Vàng là một tiền tệ hàng hoá.** Mỗi **Loại vàng** của Hộ (ví dụ "SJC miếng", "Nhẫn 9999") là một document `households/{hid}/currencies/{code}` cạnh Tiền tệ phụ, với **mã vàng** `code = XAU-<CHI|LUONG|GRAM>-<UUID v7>` (AD-7; tiền tố theo quy ước "X" cho hàng hoá của ISO 4217, nhưng không phải mã ISO). Trường: `kind: gold`, `label` (≤ 40), `unit` (`chi | luong | gram`, phải khớp mã), `price_key?` (khoá sản phẩm trong ảnh chụp giá; null = chỉ nhập tay), `fx_to_main` (Tiền chính cho **1 đơn vị**, chuỗi thập phân, AD-10), `rate_source?` (`manual | market`), `rate_source_at?` (giờ của giá thị trường đã áp). Mã, `kind`, `unit` bất biến; không xoá được (như Tiền tệ phụ, vì Giao dịch còn dùng). Loại vàng của Hộ chỉ Chủ hộ tạo, sửa; Loại vàng riêng của một Thành viên ở vùng riêng, xem dưới.
  - **Số lượng vàng là `Money(minor, code)`** như mọi số tiền: số nguyên theo đơn vị nhỏ của mã — `CHI`: 1/100 chỉ (1 ly), `LUONG`: 1/1000 lượng, `GRAM`: 1/100 g. Không có trường số lượng riêng. Nhờ vậy Thu/Chi vàng, mua/bán vàng (Chuyển khoản khác tiền tệ với `to_amount`, `to_fx_to_main`), điều chỉnh số dư, Mẫu, định kỳ, nhập/xuất, `fx_to_main` trên Giao dịch và mọi báo cáo dùng nguyên bộ máy đa tiền tệ của AD-10. Đổi đơn vị (1 lượng = 10 chỉ = 37,5 g) chỉ để hiển thị và để đổi giá của ảnh chụp sang đơn vị của Loại vàng, chỉ trong `domain/money/`; Số dư không bao giờ đổi đơn vị.
  - **Tài khoản vàng** là Tài khoản tiền `type: gold` ở sổ chung, `currency` là mã vàng; không bật được Chuyển khoản tính như Chi `[ASSUMPTION]`.
  - **Tài khoản riêng bằng vàng** (Vuong xác nhận 08/12, PRD Q-GOLD-4): Tài khoản riêng `type: fund` ở `households/{hid}/private/{membership_id}/accounts` có `currency` là mã vàng của một Loại vàng của Hộ hoặc của một **Loại vàng riêng** của chính membership đó; Chủ hộ và Người ghi tạo cho chính mình (Người xem, Người ghi tạm khoá không, như mọi Tài khoản riêng). **Không có quy tắc vùng mới:** chỉ `LedgerWriter` chọn vùng và đặt bí danh `pf:{membership_id}` như mọi Tài khoản riêng (AD-3, AD-4, AD-20); Rules vùng riêng giữ nguyên (chỉ người giữ membership `active` đọc, ghi; Chủ hộ không ngoại lệ). Định giá Quỹ đọc giá của Loại vàng của nó (`effectiveRate`) và không ghi gì ra sổ chung, nên số lượng và giá trị quy đổi chỉ có trên máy và trong tổng, tài sản ròng, biểu đồ của chủ Quỹ (AD-11).
  - **Loại vàng riêng** (Vuong xác nhận 08/12: mọi Thành viên tạo được Loại vàng cho Tài khoản riêng của mình): document `households/{hid}/private/{membership_id}/currencies/{code}` trong vùng riêng, cùng trường và cùng dạng mã `XAU-<CHI|LUONG|GRAM>-<UUID v7>` như Loại vàng của Hộ; mã, `kind`, `unit` bất biến, không xoá (mất cùng vùng riêng khi membership kết thúc, AD-3). Ghi qua `LedgerWriter` như mọi collection vùng riêng (không qua repository `currencies` của Story 7.8), nên tên, đơn vị, giá và số lượng chỉ membership đó đọc được. Giá chỉ đổi bằng thao tác của chính chủ vùng (nhập tay hoặc "Áp dụng" giá thị trường của `price_key`); `settings/currency.auto_apply_market_prices` của Hộ không áp cho nó, nên `effectiveRate` của Loại vàng riêng luôn trả giá trong document `[ASSUMPTION]`. `domain/money/` tra mã vàng trong cả hai nơi (Hộ trước, rồi vùng riêng của người đang đăng nhập).
  - **Mã vàng riêng không ra sổ chung:** Chuyển khoản từ sổ chung vào Quỹ có Loại vàng riêng ghi ở sổ chung với tiền tệ phía nguồn và Đích `pf:{membership_id}`; mã vàng riêng, `to_amount`, `to_fx_to_main` chỉ nằm trong `transfer_side` ở vùng riêng (AD-3). Quỹ có Loại vàng riêng không là Nguồn của Chuyển khoản ở sổ chung (chỉ chuyển ra tới Tài khoản riêng khác của chính mình, nằm hẳn trong vùng riêng) `[ASSUMPTION]`. Mẫu, định kỳ, Khách mời, Đám tiệc và mọi document sổ chung chỉ mang mã vàng của Hộ.
  - `[ASSUMPTION]`: Tài khoản riêng bằng vàng không làm Tài khoản nhận tiền mặc định (`default_receiving_fund_id` không trỏ tới nó, `private_receiving_currency` không bao giờ là mã vàng, nên mã vàng của Tài khoản riêng không lộ ra `members/{uid}`), `type: gold` ở vùng riêng bị từ chối, không có Quỹ chung bằng vàng.
  - **Định giá:** giá trị quy đổi của Tài khoản vàng và Tài khoản riêng bằng vàng (mọi Tài khoản tiền có `currency` là mã vàng; dòng Tài khoản tiền, tổng tài sản, tài sản ròng, biểu đồ tài sản ròng) = Số dư × **tỷ giá hiện hành hiệu lực** lúc xem (AD-11); biểu đồ tài sản ròng dùng giá hôm nay cho mọi điểm, không lưu lịch sử giá (Vuong xác nhận 08/12, PRD Q-GOLD-3) — khác Tài khoản tiền bằng Tiền tệ phụ, vốn quy đổi theo tỷ giá đã lưu của từng Giao dịch (FR-11). Báo cáo Thu/Chi, Ngân sách, tổng Đám tiệc vẫn quy đổi theo `fx_to_main` đã lưu trên Giao dịch.
  - **Ảnh chụp giá:** một document gốc `market_prices/latest`, chung cho mọi Hộ, chỉ máy chủ ghi, mọi người dùng đã đăng nhập đọc (App Check). Trường: `schema_version`, `updated_at`; `gold.{price_key}` = `{label_vi, label_en, unit: chi, buy, sell, source, source_time, fetched_at}`; `fx.{ISO}` = `{vnd_per_unit, source, source_time, fetched_at}`; `sources.{id}` = `{status: ok | error, last_success_at, consecutive_failures}`. Mọi giá là chuỗi thập phân VND (AD-10). Không chứa dữ liệu người dùng nào.
  - **Hàm lấy giá** `refreshMarketPrices`: scheduled Cloud Function v2 (TypeScript, `asia-southeast1`), mỗi 60 phút từ 07:00 đến 22:00 giờ Việt Nam (Vuong xác nhận 08/12). Nguồn (Vuong xác nhận 08/12, PRD Q-GOLD-1): tỷ giá từ bảng tỷ giá công khai của Vietcombank, ExchangeRate-API (bản Open Access, có ghi công) làm dự phòng; giá vàng từ bảng giá SJC và một nơi bán làm dự phòng; nguồn chưa kiểm xong điều khoản sử dụng hay chưa có phép bằng văn bản chỉ chạy trên `dev`, bật trên `prod` là việc "Ask Vuong"; giá nhập tay luôn dùng được. Mỗi nguồn là một adapter gồm phần tải (timeout 10 giây, User-Agent chung không mang thông tin người dùng) và phần `parse` thuần không I/O. Khoá API của nguồn (nếu có) nằm trong Secret Manager, không bao giờ trong app. Nguồn lỗi không xoá giá cũ: giữ giá tốt gần nhất kèm `fetched_at` của nó và tăng `consecutive_failures`. Kiểm hợp lý trước khi ghi: số dương, `sell ≥ buy`; giá lệch quá 15% (vàng) hay 5% (tỷ giá) so với giá đã nhận chỉ được nhận khi hai lần chạy liền nhau cho cùng giá (Vuong xác nhận 08/12). Tắt bằng `config/app.market_prices_enabled`. Mỗi lần chạy một log có cấu trúc (nguồn, số giá nhận, lỗi); cảnh báo Cloud Monitoring khi một nguồn lỗi 6 lần liền hoặc `updated_at` cũ hơn 24 giờ. Hàm không đọc dữ liệu Hộ nào và không ghi `audit_log` (không phải thao tác của người dùng).
  - **Từ ảnh chụp tới tỷ giá của Hộ:** hàm thuần `marketRateToMain` trong `domain/money/` đổi giá VND cho 1 chỉ (hay VND cho 1 đơn vị ngoại tệ) thành `fx_to_main` của một mã: đổi đơn vị vàng; Tiền chính khác VND thì quy qua tỷ giá hiện hành của VND trong Hộ (Hộ không có VND thì không có gợi ý cho vàng); tỷ giá chéo (ví dụ EUR khi Tiền chính là USD) suy từ hai giá VND. Làm tròn half-even tới 10 chữ số thập phân (giới hạn của Rules). Vàng định giá theo **giá mua vào** của nơi bán (Vuong xác nhận 08/12, PRD Q-GOLD-2); tỷ giá dùng giá mua chuyển khoản của Vietcombank `[ASSUMPTION]`.
  - **Áp dụng — luôn là thao tác của Chủ hộ (AD-10):**
    - Mặc định chỉ gợi ý: app hiện "Giá mới … · cập nhật lúc …"; Chủ hộ chạm "Áp dụng" → app ghi `fx_to_main`, `rate_source: market`, `rate_source_at` vào `currencies/{code}` bằng repository và Rules của Story 7.8 (Chủ hộ ghi; không qua `LedgerWriter` vì `currencies` không là collection sổ); ghi được khi mất mạng như mọi cài đặt Hộ.
    - Chủ hộ bật `settings/currency.auto_apply_market_prices` (mặc định tắt): không máy nào ghi gì; **tỷ giá hiện hành hiệu lực** là hàm thuần `effectiveRate(doc, quote, now)`: lấy giá của ảnh chụp khi nó còn hạn (≤ 72 giờ) và `fetched_at` muộn hơn lần đổi cuối của document (`server_updated_at`), ngược lại lấy document. Bật công tắc là thao tác chủ động của Chủ hộ; tắt thì về giá trong document.
    - Mọi chỗ điền sẵn tỷ giá (S11, Chuyển khoản, số dư ban đầu) và định giá Tài khoản vàng dùng `effectiveRate`. Thành viên khác chỉ thấy giá thị trường và dùng được nó cho riêng một Giao dịch (sửa tỷ giá của Giao dịch, FR-11); không đổi được giá hiện hành.
  - **Giao dịch cũ không bao giờ đổi:** áp giá, bật tự áp dụng hay giá mới chỉ đổi phần điền sẵn và giá trị quy đổi của Tài khoản vàng lúc xem; `fx_to_main` đã lưu giữ nguyên.
  - **Offline và độ tươi:** app nghe `market_prices/latest` bằng một listener (ngoài `LedgerStore`); mất mạng dùng bản trong cache. Mọi chỗ hiện giá thị trường ghi giờ cập nhật và nguồn; cũ hơn 24 giờ thêm "Giá có thể đã cũ"; cũ hơn 72 giờ không còn là tỷ giá hiện hành hiệu lực.
  - **Rules** (có test, AD-6): `currencies/{code}` của Hộ nhận mã trong danh sách ISO hoặc mã vàng; Loại vàng của Hộ chỉ Chủ hộ tạo, sửa, đúng các trường trên, `kind`, `unit` bất biến và khớp mã; `private/{membership_id}/currencies/{code}` (Loại vàng riêng) chỉ người giữ membership `active` tạo, sửa, đọc, Chủ hộ không ngoại lệ, chỉ nhận mã vàng, cùng kiểm trường, bất biến và không xoá; `isCurrency` của Giao dịch, Mẫu, định kỳ, Trả góp, Tài khoản tiền ở cả hai vùng nhận cả mã vàng (`^XAU-(CHI|LUONG|GRAM)-[0-9a-f-]{36}$`); ở sổ chung (`transactions`, `accounts`, `templates`, `recurring_rules`, `installment_plans`, `event_guests`) mã vàng phải là Loại vàng của Hộ (`exists(…/currencies/$(code))`, thêm một lần đọc) `[ASSUMPTION]`; `accounts` ở vùng riêng nhận mã vàng chỉ với `type: fund`, từ chối `type: gold`; Rules đọc vùng riêng không đổi (người khác, kể cả Chủ hộ, không đọc được Tài khoản riêng bằng vàng hay Loại vàng riêng); `members/{uid}.private_receiving_currency` không nhận mã vàng; `market_prices/*` đọc khi đã đăng nhập, client không ghi; `settings/currency` thêm `auto_apply_market_prices` (bool, Chủ hộ).
  - **Đám tiệc (AD-30):** Khách mời mang `gift_in_kind?` (chuỗi ≤ 200, chỉ ghi chú, không tính vào tổng nào) và từ Epic 16 thêm `gift_gold_amount?` (số nguyên > 0) + `gift_gold_currency?` (mã vàng). Tiền mừng bằng vàng vào sổ bằng Thu gắn Đám tiệc trên Tài khoản vàng; `eventTotals` đối chiếu vàng theo **số lượng** cùng mã, không theo giá; Thu và Tổng của Đám tiệc gồm khoản Thu vàng quy theo `fx_to_main` đã lưu.
  - **Nhập, xuất, MCP:** file Excel/CSV ghi cột tiền tệ của dòng vàng là "<tên Loại vàng> (<đơn vị>)" và nhập lại khớp theo đúng chuỗi đó (không phân biệt hoa thường); JSON ghi mã vàng và danh sách Loại vàng. MCP (AD-26): `list_accounts` trả mã vàng kèm `currency_label`, `unit`; `propose_*` chưa nhận mã vàng ở P1.
  - **Test:** adapter nguồn test bằng file mẫu ghi lại trong `functions/test/fixtures/market-prices/` và `fetch` giả; handler chạy trên Firestore Emulator; **không test nào gọi nguồn thật**. `domain/money/` có unit test cho đổi đơn vị, Tiền chính khác VND, tỷ giá chéo, làm tròn half-even, `effectiveRate` theo thời điểm và độ tuổi của giá.

### AD-32 — Quảng cáo Gói Miễn phí: port `AdsService`, quyết định thuần, thưởng xác minh ở máy chủ (P3)

Thêm 11/12/2026 (sprint-change-proposal-2026-12-11-ads.md; vị trí và tần suất do Vuong chốt, phần kỹ thuật `[ASSUMPTION]` của kiến trúc). Số AD-30, AD-31 để dành cho PR #73.

- **Binds:** FR-35, FR-36, FR-40 (video có thưởng), FR-47, CR-1, CR-4, CR-8
- **Prevents:** SDK AdMob lọt ra ngoài `services/impl/`; dữ liệu sổ đi tới mạng quảng cáo; quảng cáo chen vào luồng ghi; quy tắc tần suất rải trong widget nên không test được; thưởng cộng từ client nên chặn quảng cáo hay sửa app vẫn có thưởng; quảng cáo bật trước P3 vì port Gói ở P1–P2 luôn trả Miễn phí.
- **Rule:**
  - **Port** `lib/services/ads_service.dart`: interface `AdsService`, không lộ kiểu nào của SDK. `initialize(AdRequestPolicy)`; `loadNative(AdPlacement)` và `loadBanner(AdPlacement, double width)` trả `AdLoadResult` (`loaded(AdHandle)` hoặc `failed(AdFailure)` với `no_fill` · `offline` · `blocked` · `error`); `Widget buildView(AdHandle)` (widget do adapter dựng, `presentation/` chỉ đặt nó vào khung của mình); `preloadInterstitial()`; `showInterstitial()` và `showRewarded({customData, userId})` trả `AdShowResult` (`shown`, `dismissed`, `failed`, với rewarded thêm `earned`); `dispose(AdHandle)`. `AdPlacement` là enum: `home_native`, `book_native`, `banner_reports`, `banner_accounts`, `banner_book_periods`, `interstitial_after_save`, `rewarded_ai_uses`.
  - **Adapter:** `lib/services/impl/ads/admob_ads_service.dart` (app Android và iOS) là file duy nhất import `google_mobile_ads` (AD-1). Bản web dùng `adsense_ads_service.dart` (đoạn "Bản web" dưới đây). `NoAdsService` cho bản dựng không có mạng quảng cáo và khi quảng cáo tắt: mọi lần tải trả `failed(blocked)`, không khởi tạo SDK. `FakeAdsService` trong `test/support/` (dùng cả ở `integration_test/`): kết quả tải và hiện theo kịch bản, đếm lần gọi. Contract test chung cho `NoAdsService` và `FakeAdsService`; không test nào gọi AdMob thật.
  - **Quyết định thuần** trong `lib/domain/ads/` (Dart thuần, không Flutter, không I/O; đồng hồ tiêm vào `DateTime Function() now`):
    - `adsEligibility(AdsContext)` → `allowed` hoặc `blocked(lý do)`. Chặn khi: `ads_enabled` tắt; bản web mà `ads_web_enabled` tắt, Hộ bật Ăn uống (hay chưa biết), hoặc điều khoản đã đồng ý dưới `webAdsPolicyVersion` (2); Gói của Hộ đang mở không phải Miễn phí (`HouseholdPlanReader` của AD-29); Thành viên trẻ em (`is_child`, AD-23); chưa có đồng ý xử lý cốt lõi (AD-24); màn khoá app (S6) hay màn bắt buộc cập nhật (S7) đang hiện.
    - `bookAdSlots(số khối ngày có Giao dịch, cấu hình)` → các vị trí chèn: sau khối thứ `every_days`, `2 × every_days`, … tối đa `max_per_period`; không bao giờ trong một khối.
    - `nativeAdVisible(dismissedAt, now, cấu hình)`: ✕ ẩn thẻ `ads_native_dismiss_hours` giờ.
    - `interstitialDecision(InterstitialState, SaveEvent, cấu hình, now)` → `show` hoặc `skip(lý do)` cùng trạng thái mới. `SaveEvent`: `is_new`, `source` (`in_app_form` · `outside_entry` (widget, thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt, AD-28) · `import` · `proposal` · `batch`), `save_and_continue`, `online`, `household_created_at`. Chỉ `is_new` + `in_app_form` + không `save_and_continue` + `online` mới tính là một lần lưu hợp lệ. Hiện khi: lần lưu hợp lệ thứ `min_saves` trở lên kể từ lần hiện trước, ≥ `min_interval_minutes` từ lần hiện trước, < `max_per_day` lần trong ngày, Hộ đã tạo ≥ `grace_days` ngày, và đã có quảng cáo tải sẵn (không bao giờ chờ tải). Ngày tính theo giờ Việt Nam (UTC+7) như FR-40.
    - Trạng thái (bộ đếm lần lưu, giờ hiện gần nhất, số lần trong ngày, giờ ✕ của thẻ) nằm trên máy, theo thiết bị và Người dùng, không đồng bộ; dọn khi đăng xuất (AD-15).
  - **Remote Config** (qua `FeatureFlags`, có mặc định đóng gói trong `featureFlagDefaults` và `remoteconfig.template.json`; giá trị sai hay ngoài khoảng → mặc định):

    | Khoá | Mặc định | Khoảng |
    | --- | --- | --- |
    | `ads_enabled` | `false` (P3 bật trên `prod` cùng Gói trả phí) | bool |
    | `ads_web_enabled` (thêm 29/12/2026) | `false` | bool |
    | `ads_home_native_enabled`, `ads_book_native_enabled`, `ads_banner_enabled`, `ads_interstitial_enabled` | `true` | bool |
    | `ads_book_native_every_days` | 8 | 1–60 |
    | `ads_book_native_max_per_period` | 3 | 0–10 |
    | `ads_native_dismiss_hours` | 24 | 1–720 |
    | `ads_banner_screens` | `reports,accounts,book_periods` | tập con của ba giá trị này |
    | `ads_interstitial_min_saves` | 4 | 1–50 |
    | `ads_interstitial_min_interval_minutes` | 10 | 1–1440 |
    | `ads_interstitial_max_per_day` | 4 | 0–20 |
    | `ads_interstitial_grace_days` | 3 | 0–30 |
    | `ads_interstitial_snackbar_ms` | 800 | 300–3000 |
    | `ads_rewarded_enabled` | `false` (bật cùng Trợ lý AI) | bool |
    | `ads_rewarded_ai_uses` | 5 | 1–50 |
    | `ads_rewarded_max_per_day` | 3 | 0–10 |

    Remote Config chỉ chỉnh được con số và bật/tắt; nó không mở được các chỗ "không bao giờ" của FR-35 (màn nhập liệu, trẻ em, Gói trả phí, sửa/xoá, offline, ghi từ ngoài app).
  - **Mã quảng cáo:** App ID AdMob và mã từng vị trí theo flavor, là hằng lúc build (không bí mật, không ở Remote Config): `dev` luôn dùng mã thử của Google; `prod` dùng mã thật. App ID vào `AndroidManifest.xml` qua `manifestPlaceholders` theo flavor (iOS: `Info.plist`, P3). Máy thử của nhóm khai là test device.
  - **Bản web: AdSense** (thêm 29/12/2026, Vuong chốt; sprint-change-proposal-2026-12-29-web-ads.md):
    - `lib/services/impl/ads/adsense_ads_service.dart` là file duy nhất chạm mã AdSense. Chỉ `loadBanner`; native và video trả `failed(blocked)`. Kích thước chuẩn cố định 320×50 hoặc 468×60 (khung tối đa 64).
    - Script của Google chỉ được thêm vào trang ở lần `loadBanner` đầu tiên, tức sau khi `adsEligibility` cho phép và màn đang mở được có banner; không bao giờ nằm trong `web/index.html`. Trước đó `WebAdsCheck` đọc Gói và `settings/nutrition` thẳng từ máy chủ, không từ cache; chưa có câu trả lời thì chặn. Trang giữ script tới khi tải lại.
    - **Rủi ro đã chấp nhận:** script cùng origin nên đọc được DOM (gồm cây semantics của AD-18), IndexedDB và phiên đăng nhập. AdSense cấm đặt quảng cáo trong iframe nên không cách ly được.
    - `AdHandle.unfilled` báo mạng không có quảng cáo sau khi khung đã hiện; khung biến mất.
    - `ADSENSE_CLIENT`, `ADSENSE_SLOT_BANNER` là dart-define (không bí mật). Thiếu: `dev` vẽ banner mẫu của app (`SampleAdsService`), `prod` không có quảng cáo. Auto ads phải tắt trong AdSense: nó tự chèn quảng cáo vào màn nhập liệu.
  - **Yêu cầu quảng cáo:** SDK khởi tạo lười, chỉ khi `adsEligibility` lần đầu cho phép. Mọi yêu cầu không cá nhân hoá (`npa=1`) tới khi có mục đích `ads_personalization` (Q-ADS-1). `maxAdContentRating` = `PG` `[ASSUMPTION]`; nhóm danh mục nhạy cảm (cờ bạc, vay tiêu dùng, tiền mã hoá) chặn trên AdMob Console `[ASSUMPTION]`. Không gửi keyword, content URL hay custom targeting. Form đồng ý UMP chỉ khi phát hành ở vùng cần nó (EEA, UK) `[ASSUMPTION]`, qua API consent của `google_mobile_ads` trong adapter.
  - **Dữ liệu đi ra:** không gì của sổ (AD-15). `customData` của video có thưởng chỉ là mã vé ngẫu nhiên; `userId` là `uid`. Analytics (sau đồng ý, AD-17): `ad_shown`, `ad_closed`, `ad_failed`, `ad_remove_ads_tapped`, `ad_reward_granted`, chỉ tham số `placement` và `reason`.
  - **Video có thưởng (SSV):**
    - Command `startRewardedAd` (callable, `defineCommand`, cần mạng): kiểm Hộ Miễn phí, người gọi không phải Thành viên trẻ em, chưa quá `ads_rewarded_max_per_day` lần thưởng hôm nay của Hộ, rồi tạo `reward_tickets/{ticket_id}` (chỉ máy chủ ghi; `uid`, `hid`, `purpose: ai_uses`, `amount`, `status: pending | granted | expired`, `created_at`, `expires_at` = +1 giờ) và trả `ticket_id`.
    - App gọi `showRewarded(customData: ticket_id, userId: uid)`. AdMob gọi HTTP function `admobRewardCallback` (GET). Hàm kiểm chữ ký ECDSA bằng khoá công khai của Google (`verifier-keys.json`, cache theo `key_id`), kiểm `ad_unit` thuộc danh sách của flavor, `custom_data` là vé `pending` chưa hết hạn, `user_id` khớp `uid` của vé, `transaction_id` chưa dùng (`reward_transactions/{transaction_id}`, chỉ máy chủ).
    - Trong một transaction Firestore: vé thành `granted`, Lượt AI thưởng cộng vào bộ đếm của Hộ trong ngày (`households/{hid}/server/ai_usage/{yyyy-mm-dd}.bonus`, chỉ máy chủ; hình dạng đầy đủ chốt cùng Trợ lý AI, Deferred), một dòng `audit_log` (không token, không chữ ký) và log có cấu trúc. Callback đã xử lý luôn trả 200, kể cả khi từ chối (có log) `[ASSUMPTION]`.
    - Rules: người tạo vé đọc được vé của mình để hiện "+5 Lượt AI"; client không bao giờ tự cộng Lượt AI.
  - **Test:**
    - Unit test hàm thuần với đồng hồ giả: mọi điều kiện của FR-35, ranh giới 10 phút và 4 lần, đổi ngày lúc 00:00 giờ Việt Nam, ngày thứ 3 sau khi tạo Hộ, cấu hình sai hay ngoài khoảng.
    - Widget test và `integration_test` dùng `FakeAdsService`.
    - Command và HTTP function test trên Emulator, với cặp khoá ECDSA sinh trong test và URL khoá tiêm vào.

### AD-33 — Quyền lợi Gói nhiều nguồn: mua, tặng, mã ưu đãi (P3)

Thêm 11/12/2026 (sprint-change-proposal-2026-12-11-ads.md, phần B; Vuong chốt: Premium miễn phí cho gia đình, quà tặng khuyến mãi, cấp và thu hồi từ trang quản trị). Chốt hàng "Mô hình entitlement" của Deferred. Chi tiết dưới đây là `[ASSUMPTION]` của kiến trúc.

- **Binds:** FR-25 (chủ đề trả phí), FR-33, FR-34, FR-35, FR-69, FR-70, FR-71
- **Prevents:** client tự mở Gói; hai nơi tính Gói cho ra hai kết quả; quà tặng hết hạn mà Hộ vẫn Premium tới lần chạy job sau; thu hồi một mua hàng của cửa hàng từ phía OurMoney; mã ưu đãi bị đoán hay đổi lặp.
- **Rule:**
  - **Nguồn** là document `entitlements/{id}` (collection gốc, UUID v7, chỉ máy chủ ghi; chủ đọc bản của mình): `owner_uid`, `source` (`store` · `grant` · `promo`), `tier` (`premium` · `ai_ultra_plus`), `applied_hid` (null = chưa áp), `starts_at`, `expires_at` (null = trọn đời, chỉ `grant`), `revoked_at`, `revoked_by`, `reason` (bắt buộc với `grant` và khi thu hồi), `store_ref` (mã RevenueCat, chỉ `store`), `promo_batch_id` (chỉ `promo`), `created_by`, `created_at`, `server_updated_at`.
  - **Gói đi theo người nhận** như Gói mua (PRD FR-33, Q-ADM-2): nguồn thuộc `owner_uid`, áp cho một Hộ người đó là Chủ hộ hoặc Người ghi (kể cả Người ghi tạm khoá); có đúng một Hộ như vậy thì Command tự áp; đổi Hộ bằng Command `applyEntitlement`. Người nhận rời Hộ, bị xoá khỏi Hộ hay xoá tài khoản → nguồn về chưa áp (FR-34).
  - **Gói hiệu lực** là hàm thuần `effectivePlan(nguồn, now)`: nguồn còn hiệu lực = chưa thu hồi, `starts_at ≤ now`, `expires_at` null hoặc > now, chủ còn là Thành viên đang hoạt động của Hộ; chọn tier cao nhất (`ai_ultra_plus` > `premium` > `free`), bằng nhau thì hạn xa nhất (null là xa nhất). Một bản Dart trong `lib/domain/plan/` và một bản TypeScript trong `functions/src/plan/`, chạy cùng bộ ca thử JSON trong `test/fixtures/effective_plan_cases.json` để không lệch nhau.
  - **Tóm tắt cho client:** mỗi khi nguồn hay Thành viên đổi, máy chủ gọi `recomputeHouseholdPlan(hid)` (trong cùng Command, webhook hay job) và ghi `households/{hid}/server/plan`: `tier`, `source`, `expires_at`, `sources` (danh sách rút gọn `tier`, `source`, `expires_at`, `owner_uid` của các nguồn đang áp), `server_updated_at`. Thành viên đọc được (AD-6). Adapter `FirestoreHouseholdPlanReader` thay `FreeHouseholdPlanReader` (AD-29) và adapter `ThemeEntitlement` P3 đọc document này rồi chạy `effectivePlan(sources, now)` trên máy, nên hết hạn có hiệu lực ngay cả khi job chưa chạy. Offline: dùng bản cache gần nhất.
  - **Job `expireEntitlements`** (theo lịch, mỗi giờ): tìm nguồn vừa hết hạn, gọi `recomputeHouseholdPlan`, không xoá nguồn.
  - **Thu hồi:** `grant` và `promo` thu hồi bằng `adminRevokeEntitlement` (đặt `revoked_at`, `revoked_by`, `reason`; không xoá). `store` không thu hồi được từ OurMoney: trang quản trị hiện link Google Play Console và RevenueCat; kết quả hoàn tiền hay thu hồi về qua webhook.
  - **`store`:** HTTP function `revenueCatWebhook` kiểm header bí mật (Secret Manager), idempotent theo `event.id` (`revenuecat_events/{event_id}`, chỉ máy chủ), tạo hoặc cập nhật nguồn `store` theo sự kiện (mua, gia hạn, hết hạn, huỷ, hoàn tiền, chuyển); `REFUND` hay `CANCELLATION` sau khi đã dùng thì tạo dấu hiệu gian lận (AD-34). Màn mua (FR-33) là việc của epic Gói trả phí sau này; webhook không cần màn đó.
  - **Mã ưu đãi:** `promo_batches/{batch_id}` (`prefix`, `count`, `tier`, `duration_days`, `redeem_until`, `max_uses_per_code`, `disabled_at`, `created_by`), `promo_codes/{code_hmac}` (ID là HMAC-SHA256 của mã đã chuẩn hoá với `PROMO_CODE_PEPPER` trong Secret Manager; `batch_id`, `uses`, `disabled_at`; không lưu mã gốc), `promo_redemptions/{id}` (`code_hmac`, `batch_id`, `uid`, `device_hash`, `entitlement_id`, `created_at`). Mã dạng `PREFIX-XXXX-XXXX-XXXX` (Crockford base32, 60 bit ngẫu nhiên); chỉ hiện một lần khi tạo lô (tải CSV) rồi không xem lại được.
  - **`redeemCode`** (callable, cần mạng, App Check bắt buộc, kiểm trong handler để đếm lần thất bại): chuẩn hoá mã → HMAC → kiểm lô còn hạn và chưa tắt, mã chưa tắt và còn lượt, người gọi chưa đổi mã nào của lô đó, người gọi không bị chặn đổi mã; giới hạn tần suất 5 lần mỗi giờ theo `uid` và 10 lần mỗi ngày theo `device_hash` (HMAC của `deviceId` với pepper) `[ASSUMPTION]`; đủ thì trong một transaction: tăng `uses`, tạo `promo_redemptions` và nguồn `promo`, tự áp nếu được, `recomputeHouseholdPlan`, `audit_log`. Lỗi trả loại cố định (`invalid`, `expired`, `used_up`, `already_redeemed`, `blocked`, `rate_limited`), không bao giờ nói mã khác có tồn tại không.
  - **iOS (P3 trở đi):** app iOS không có ô nhập mã và không link ra ngoài (App Store 3.1.1); ưu đãi trên iOS dùng Offer Codes của Apple qua RevenueCat (nguồn `store`).
  - **Test:** unit test `effectivePlan` (Dart và TS, cùng bộ ca JSON, đồng hồ giả); Command và webhook trên Emulator qua `firebase-functions-test`; test Rules cho mọi collection mới; không test nào gọi RevenueCat thật.

### AD-34 — Trang quản trị: claim `admin`, Command quản trị, thống kê tổng hợp (P3)

Thêm 11/12/2026 (phần B của proposal; Vuong chốt: trang quản trị có số người dùng, thời lượng và tần suất dùng; cấp, thu hồi Premium; thu hồi khi gian lận). Chi tiết là `[ASSUMPTION]` của kiến trúc.

- **Binds:** FR-69, FR-70, FR-71, CR-2, CR-11, NFR-6
- **Prevents:** người vận hành đọc sổ của gia đình nào; cấp quyền quản trị từ trong app; thao tác quản trị không truy vết được; trang quản trị đọc thẳng Firestore nên một lỗi Rules lộ dữ liệu; thống kê quét toàn bộ dữ liệu mỗi lần mở trang.
- **Rule:**
  - **Danh tính:** custom claim Firebase Auth `admin: true`. Chỉ đặt bằng script `tool/admin/set_admin_claim.ts` (Admin SDK, chạy trên máy với tài khoản dịch vụ của project; tham số `--project`, `--email`, `--revoke`). Chạy trên `prod` là việc "Ask Vuong". Không Command nào cấp claim.
  - **Command quản trị** dùng `defineCommand` với tuỳ chọn `requireAdmin`: kiểm `auth.token.admin === true`, App Check, và với thao tác thay đổi (tặng, thu hồi, khoá, chặn, tạo lô, tắt) `auth_time` ≤ 15 phút `[ASSUMPTION]`. Mỗi Command quản trị ghi một dòng `audit_log` (`actor_uid`, `action`, `target_uid` hay `target_id`, `reason`, giờ máy chủ); `audit_log` không ai xoá được, kể cả admin (Rules và không có Command xoá).
  - **Không bao giờ đọc sổ:** Command quản trị chỉ đọc `users/{uid}` (email qua Admin Auth, ngày tạo, `last_active_on`), `admin_user_meta`, `entitlements`, `promo_*`, `fraud_flags`, `admin_stats_daily`, và số Thành viên, Vai trò của người đó trong mỗi Hộ (ID Hộ, không tên Hộ). Không Command quản trị nào đọc `transactions`, `accounts`, `categories`, vùng riêng hay tên Hộ. Rules của sổ không đổi; claim `admin` không mở thêm Rules nào. Có test kiểm điều này (đọc bằng token admin bị từ chối).
  - **Trang:** route `/admin` (và con) trong bản web và app Android, ngoài shell của Hộ; `redirect` của router chỉ cho vào khi ID token có claim `admin` (làm mới token khi mở), còn lại → `/home`. App Android có `/admin` từ Story 24.18 (Vuong chốt 02/01/2027). Mọi dữ liệu qua Command quản trị, không truy vấn Firestore trực tiếp. Code ở `presentation/admin`, `domain/admin`, `services/admin_api` (adapter gọi callable trong `services/impl/`).
  - **Dấu ngày dùng:** khi app vào foreground và đã đăng nhập, nếu ngày hôm nay (giờ Việt Nam) khác ngày đã ghi trên máy, app ghi một lần: `users/{uid}.last_active_on` = `YYYY-MM-DD` và `users/{uid}/activity/{YYYY-MM}` với `days` (mảng số ngày, `arrayUnion`) và `platforms` (`android` · `web` · `ios`, `arrayUnion`). **Mức thứ hai** (Vuong chốt 11/12/2026): lần đầu trong ngày có thêm, sửa hoặc xoá giao dịch, `LedgerWriter` phát một tín hiệu "đã ghi" (không kèm nội dung) cho bộ ghi dấu, bộ này thêm số ngày vào `recorded_days` (`arrayUnion`) của cùng document tháng; ngày lấy theo giờ Việt Nam trên máy lúc thao tác, nên ghi offline vẫn vào đúng ngày; tối đa 2 lần ghi dấu mỗi người mỗi ngày. **Không** suy ngày dùng từ dữ liệu sổ (không quét `transactions` hay `edited_at`), vì bỏ sót người chỉ xem, lệch ngày khi offline và chạm dữ liệu sổ. Rules: chỉ chính người đó ghi; `last_active_on` là hôm nay ±1 ngày theo giờ máy chủ; `days` và `recorded_days` chỉ thêm số 1–31; `platforms` chỉ ba giá trị. Không số tiền, không nội dung. Offline thì ghi khi có mạng (cache Firestore). Máy chủ xoá `activity` cũ hơn 13 tháng trong job hằng đêm (PRD Q-ADM-3). Cơ sở xử lý: xử lý cốt lõi, không cần đồng ý riêng (PRD Q-ADM-1); mục đích (chỉ ba mục đích này): vận hành và tối ưu hạ tầng kỹ thuật theo mức sử dụng thực tế; thống kê tổng hợp để cải thiện dịch vụ; phát hiện và ngăn chặn gian lận, lạm dụng (CR-11). Không dùng cho mục đích khác: không gửi sang Analytics hay mạng quảng cáo, không dùng để nhắm quảng cáo.
  - **Thống kê hằng đêm:** job `aggregateAdminStats` (01:00 giờ Việt Nam) ghi `admin_stats_daily/{YYYY-MM-DD}`: `users_total`, `households_total`, `signups` (theo `created_at` trong ngày), `dau` = count `last_active_on == d`, `wau` = count `last_active_on ≥ d−6`, `mau` = count `last_active_on ≥ d−29` (đếm bằng truy vấn `count()`; đúng vì `last_active_on` là ngày dùng gần nhất), `stickiness` = dau/mau, `recorders_dau` (số người có `recorded_days` chứa ngày d), `frequency_buckets` (1, 2–7, 8–20, 21+ ngày dùng trong 30 ngày) và `recording_buckets` (cùng bốn nhóm, theo số ngày có ghi sổ; cả hai đọc `activity` của tháng này và tháng trước qua collection group, khoảng 2 lần đọc mỗi người dùng hoạt động mỗi đêm), `platforms`, `premium_by_source` (count nguồn đang hiệu lực theo `source`). Cùng job ghi `admin_user_meta/{uid}` (`active_days_30`, `recorded_days_30`, `platforms`, `last_active_on`) cho người dùng có hoạt động. Phép tính là hàm thuần TS (`functions/src/admin/stats.ts`) với dữ liệu giả và đồng hồ giả. Trang chỉ đọc các tổng hợp này qua `adminGetStats`.
  - **Thời lượng sử dụng:** không tự đo. Lấy từ Google Analytics 4 (thời gian tương tác, phiên mỗi người, giữ chân), chỉ người đã đồng ý Analytics (AD-17, AD-24); trang hiện link tới GA4 của project và ghi rõ giới hạn đó. Xuất BigQuery sang Looker Studio để sau (Deferred).
  - **Dấu hiệu gian lận:** máy chủ tạo `fraud_flags/{id}` (`kind`, `uid`, `evidence` chỉ gồm số đếm và ID, `status` `open` · `dismissed` · `actioned`, `created_at`, `resolved_by`, `note`) khi: ≥ 3 tài khoản đổi mã từ cùng `device_hash` trong 30 ngày; ≥ 5 lần đổi mã trong 10 phút của một `uid`; ≥ 3 lần App Check thất bại khi đổi mã trong 24 giờ; `REFUND`/`CANCELLATION` từ RevenueCat sau khi đã dùng Gói; một Command bị giới hạn bởi Gói nhận Gói client khai khác Gói máy chủ. Ngưỡng `[ASSUMPTION]`. Không gì tự thu hồi; admin xử lý tay qua `adminResolveFraudFlag` và các hành động ở trang Người dùng.
  - **Khoá tài khoản:** `adminSetUserDisabled` gọi Admin Auth `updateUser(disabled)` và thu hồi refresh token; mở khoá thì ngược lại. Không xoá dữ liệu.
  - **Test:** unit test hàm thống kê và luật dấu hiệu gian lận (đồng hồ giả); Command quản trị trên Emulator (thiếu claim bị từ chối, `auth_time` cũ bị từ chối, có `audit_log`, không đọc collection sổ); test Rules: người không có claim không đọc collection quản trị, token có claim vẫn không đọc được sổ của Hộ mình không thuộc và không đọc thẳng collection quản trị, ghi `activity` sai bị từ chối; `integration_test` của trang quản trị với `AdminApi` giả; không test nào gọi GA4, RevenueCat hay AdMob thật.

### AD-35 — Ăn uống: dữ liệu ngoài sổ, kho và cổng ghi riêng, công thức là hàm thuần

- **Binds:** FR-72, FR-73, FR-74, FR-75, FR-76, FR-77, FR-78; FR-4, FR-5, FR-20, FR-31, NFR-2, NFR-8, CR-12
- **Prevents:** dữ liệu Ăn uống lọt vào `LedgerStore`, Số dư, Báo cáo hay `LedgerWriter`; mỗi màn tự tính BMR, mục tiêu, tổng kcal theo một cách; mục tiêu, tổng, thâm hụt, cân kế hoạch bị lưu cứng rồi lệch khi sửa hồ sơ; dấu "Đã mua" chỉ nằm trên một máy; nhập lại file Excel tạo trùng; tên người thật bị cố định trong code; dữ liệu sức khoẻ đi vào Analytics, log hay `audit_log`; hệ thống mời, vai trò thứ hai.
- **Rule:**
  - **Không phải dữ liệu sổ.** Năm collection mới ở **phần chung của Hộ** (mọi Thành viên còn hiệu lực đọc, Vuong 13/12), không có vùng riêng, không đi qua `LedgerStore`, `LedgerWriter`, `ledgerVisibility` hay `balanceContribution`:
    - `households/{hid}/nutrition_foods/{id}` (UUID v7; UUID v5 khi nhập): `name` (≤ 80), `short_name?` (≤ 40), `unit` (≤ 20), `grams_per_unit` (số > 0, ≤ 5000), `kcal_per_100g` (0–900), `protein_per_100g`, `carb_per_100g`, `fat_per_100g` (0–100), `group` (≤ 40), `portion_g?` (> 0, ≤ 5000), `favorite` (bool), `sort_order?` (số nguyên), `shopping` (`cook | ready_made`), `note?` (≤ 500), `import_batch_id?`.
    - `households/{hid}/nutrition_profiles/{id}` (UUID v7; UUID v5 khi nhập): `display_name` (≤ 40), `membership_id?` (≤ 36; null = người không dùng app), `sex` (`male | female`), `age` (10–100), `height_cm` (100–250), `start_weight_kg` (20–300), `activity` (`sedentary | light | moderate | active | very_active`), `plan_start_on` (`YYYY-MM-DD`), `goal_weight_kg` (20–300), `plan_weeks` (1–104), `min_kcal_override?` (800–3000), `tolerance_pct` (0–50), `protein_g_per_kg` (0,5–3), `fat_pct` (10–50), `consent_id` (≤ 36), `import_batch_id?`. Mọi ngưỡng là `[ASSUMPTION]`.
    - `households/{hid}/nutrition_plan_items/{id}` (UUID v7; UUID v5 khi nhập hoặc áp dụng đề xuất): `profile_id`, `occurred_on` (`YYYY-MM-DD`), `meal` (`breakfast | lunch | snack | dinner`; thứ tự trong ngày breakfast, lunch, snack, dinner như file Excel), `food_id`, `quantity` (số > 0, ≤ 10000, theo `unit` của Thực phẩm), `status` (`open | eaten | skipped`), `unplanned` (bool; `true` thì `status` là `eaten`), `cooking?` (≤ 80), `note?` (≤ 500), `sort_order?`, `origin` (`manual | import | ai`), `proposal_id?`, `import_batch_id?`.
    - `households/{hid}/nutrition_weights/{id}` (UUID v7; UUID v5 khi nhập): `profile_id`, `occurred_on`, `weight_kg` (20–300), `note?` (≤ 200), `import_batch_id?`.
    - `households/{hid}/nutrition_shopping_ticks/{id}`: ID = **UUID v5 `(hid, "nutrition:tick:" + range_key + ":" + food_id)`** (thêm vào danh sách AD-7), `range_key` = `<mã bữa đầu>-<mã bữa cuối>` với mã bữa `YYYYMMDD` + số bữa (1 sáng, 2 trưa, 3 phụ, 4 tối), `food_id`, `bought` (bool). Hai máy cùng đánh dấu một dòng ghi cùng một document; "Bỏ hết dấu" đặt `bought: false`, không xoá.
    - Số là `double` chỉ ở đây (gram, kcal, kg không phải tiền; quy tắc Money của AD-10 không áp dụng); làm tròn chỉ khi hiển thị.
  - **Cài đặt:** `households/{hid}/settings/nutrition` (Chủ hộ ghi, như AD-6): `enabled` (bool, mặc định không có document = tắt), `consent_id` (bằng chứng của lần bật, bắt buộc khi `enabled: true`), `ai_enabled` (bool, mặc định tắt, AD-36). Tắt module chỉ ẩn lối vào; không xoá, không ghi gì vào dữ liệu.
  - **Cổng ghi riêng `NutritionWriter`** (port ở `domain/nutrition/`, adapter duy nhất dựng DTO ở `data/firestore/nutrition/`, mỗi collection một DTO giữ trường lạ như AD-20): đặt đủ trường AD-12 (`write_op ∈ {create, update, delete, restore}`, `edited_at`, `updated_by`, `schema_version`, `write_id`, `created_by`, `created_at`, `server_updated_at`), xoá mềm, khôi phục trong 30 ngày, bản sửa `edited_at` muộn hơn thắng, chia batch theo AD-12. **Không** có outbox riêng, Lịch sử sửa hay bản ghi đi kèm: Firestore SDK gửi lại lần ghi chờ; lần ghi bị từ chối khi app đang mở hiện snackbar "Không lưu được"; mất cache trước khi gửi thì mất thay đổi chưa gửi `[ASSUMPTION: chấp nhận vì không phải dữ liệu tiền]`. Trạng thái "Đang chờ" của một dòng lấy từ `hasPendingWrites` của snapshot.
  - **Kho riêng `NutritionStore`** (một mỗi Hộ, `@Riverpod(keepAlive: true)`, chỉ dựng khi `settings/nutrition.enabled`): listener delta theo AD-21 cho năm collection (mốc riêng mỗi collection, đối soát định kỳ, nhận bản lạc quan), tải **toàn bộ** dữ liệu Ăn uống của Hộ, không cửa sổ thời gian `[ASSUMPTION: xem lại khi một Hộ vượt 20.000 món]`. Màn đọc qua provider dẫn xuất có `.select` (docs/riverpod-guide.md), không tự query Firestore. Tắt module hoặc rời Hộ huỷ listener; dọn cache theo AD-15.
  - **Giá trị suy ra không lưu (AD-11):** mức tối thiểu, BMR, TDEE, BMI, ★ mục tiêu ngày/tuần, thâm hụt, số tuần, macro, đánh giá kế hoạch, gram và dinh dưỡng của món, tổng ngày, trạng thái ngày, bảng tuần, cân kế hoạch, danh sách đi chợ đều là **hàm Dart thuần** trong `lib/domain/nutrition/` (`energyPlan`, `itemNutrients`, `dayTotals`, `dayStatus`, `weekTable`, `planWeightOn`, `mealRange`, `shoppingList`), không I/O, trả giá trị hoặc `Result`. Công thức đúng như PRD FR-73, FR-75, FR-77 (khớp file Excel); bộ vector test dùng chung `test/fixtures/nutrition/energy_plan_vectors.json` (dữ liệu bịa) cho Dart và bản TypeScript của AD-36.
  - **Quyền (Rules, có test cho từng điều kiện, AD-6):** đọc: Thành viên còn hiệu lực; tạo, sửa, xoá, khôi phục năm collection: Chủ hộ và Người ghi không tạm khoá; **ngoại lệ tự ghi** (Vuong chốt 13/12/2026, PRD Q-NUT-2) cho Người xem và Người ghi tạm khoá, chỉ khi `get(nutrition_profiles/{profile_id}).data.membership_id == get(members/{auth.uid}).data.membership_id` (hồ sơ gắn với chính người ghi; một `get` hồ sơ, `members/{uid}` đã đọc để lấy vai trò): `nutrition_plan_items` — `update` chỉ đổi `status`, `quantity` và các trường AD-12 (`diff().affectedKeys()` nằm trong tập đó), `create` chỉ món `unplanned == true`, `status == 'eaten'`, `origin == 'manual'`, `delete`/`restore` chỉ món `unplanned == true` `[ASSUMPTION]`; `nutrition_weights` — `create`, `update`, `delete`, `restore`; mọi thứ khác (món của người khác, đổi `profile_id`/`food_id`/ngày/bữa, `nutrition_profiles` kể cả của mình `[ASSUMPTION]`, `nutrition_foods`, `nutrition_shopping_ticks` `[ASSUMPTION]`, `settings/nutrition`) bị từ chối; `profile_id` bất biến trên món và lần cân; kiểm kiểu, enum, độ dài, khoảng số của từng trường như trên, `unplanned == true` ⇒ `status == 'eaten'`, `profile_id`/`food_id` là chuỗi ≤ 36 (với Chủ hộ, Người ghi **không** tra document được trỏ tới, không tốn `get`; món trỏ tới hồ sơ hay Thực phẩm đã xoá được giải khi đọc: hồ sơ đã xoá ẩn món, Thực phẩm đã xoá hiện "(đã xoá)"); `nutrition_profiles` khi tạo phải có `consent_id` trỏ tới `consents/{consent_id}` tồn tại (một `exists`); mỗi `membership_id` tối đa một hồ sơ được kiểm ở use case, không ở Rules. `settings/nutrition`: Chủ hộ ghi; `enabled: true` cần `consent_id` tồn tại. Rules **không** đọc `settings/nutrition.enabled` để chặn ghi (bật/tắt là việc của app).
  - **Đồng ý (CR-12, AD-24):** `recordConsent` thêm hai mục đích: `nutrition` (Chủ hộ bật module) và `nutrition_profile` (người lập hồ sơ xác nhận đồng ý của người được lập; trường thêm `subject_profile_id`, `subject_is_self`). Cả hai cần mạng; app gọi trước rồi mới ghi `settings/nutrition` hay hồ sơ mang `consent_id` trả về.
  - **Xoá hẳn:** Command mới `purgeNutritionProfile(hid, profile_id)` (Chủ hộ, hoặc Thành viên có `membership_id` của hồ sơ): ghi xác ghi rồi xoá cứng hồ sơ, mọi món và lần cân có `profile_id` đó (AD-5). `removeMember`, `leaveHousehold`, `deleteAccount` gọi cùng phần lõi cho hồ sơ gắn `membership_id` của người đi (Vuong chốt 13/12/2026, PRD Q-NUT-6). `deleteHousehold` đã `recursiveDelete` cả cây Hộ (thêm assert vào test sẵn có). Dọn xoá mềm quá 30 ngày đi cùng job dọn sẵn có.
  - **Nhập Excel (AD-25):** đọc `.xlsx` trên máy bằng `xlsx_reader` sẵn có (AD-15), cần mạng, chỉ-cho-tạo, `import_batch_id`, hoàn tác bằng xoá mềm. ID UUID v5: Thực phẩm `(hid, "nutrition:food", tên chuẩn hoá)`; món `(hid, "nutrition:plan:" + profile_id, ngày + bữa + food_id + thứ tự trong cùng khoá)`; lần cân `(hid, "nutrition:weight:" + profile_id, ngày + thứ tự)`; hồ sơ mới `(hid, "nutrition:profile", tên sheet chuẩn hoá)`. Sheet người tìm theo mẫu tên, **không** cố định tên người trong code; ánh xạ người do người nhập chọn. "Cập nhật Thực phẩm theo file" là `update` thường qua `NutritionWriter`, không hoàn tác.
  - **Dữ liệu đi ra (AD-15):** Analytics, log, báo cáo lỗi, `audit_log`, thông báo không chứa tên Thực phẩm, tên món, cách nấu, số lượng, kcal, dinh dưỡng, cân nặng, chiều cao, tuổi, giới tính, ghi chú hay `display_name`. Sự kiện Analytics chỉ mang loại thao tác và số đếm. File JSON xuất (FR-31) gồm năm collection và `settings/nutrition`. Chữ "Gửi danh sách" tạo trên máy, đi qua bảng chia sẻ của hệ thống (`share_plus`) hoặc Web Share API / clipboard; không SDK Zalo, không gửi qua máy chủ.
  - **Test:** chỉ Emulator hoặc bản nhớ; mọi hàm thuần có unit test với vector bịa; file Excel thật của gia đình không bao giờ vào repo, fixture hay log — fixture `.xlsx` sinh bằng script với tên "Người A", "Người B" và số bịa.

### AD-36 — Thực đơn từ AI qua MCP: công cụ Ăn uống và đề xuất `meal_plan`

- **Binds:** FR-79; FR-58, FR-59, FR-60, FR-73, FR-75
- **Prevents:** AI ghi thẳng thực đơn; app phải gọi mô hình AI hay giữ API key; AI đọc dữ liệu sức khoẻ khi Chủ hộ chưa cho; Người xem áp dụng đề xuất (kể cả cho hồ sơ của mình); công thức mục tiêu ở máy chủ lệch app.
- **Rule:**
  - Dùng nguyên máy chủ MCP của AD-26 (HTTP function `mcp`, token, OAuth, kiểm lại mỗi request, giới hạn tần suất, quan sát, thu hồi). Không Function mới, không secret mới, không gọi mô hình AI nào từ app hay máy chủ.
  - **Cổng thêm:** công cụ Ăn uống chỉ được đăng ký cho request khi `settings/nutrition.enabled` và `settings/nutrition.ai_enabled` của Hộ đều bật (cùng các cổng của AD-26); gọi khi tắt trả lỗi "Ăn uống chưa bật cho AI". Phạm vi OAuth dùng lại `ledger:read` (công cụ đọc) và `ledger:propose` (đề xuất) `[ASSUMPTION]`.
  - **Công cụ đọc** (mọi vai trò): `list_foods` (mọi Thực phẩm còn sống: id, tên, tên ngắn, đơn vị, gram mỗi đơn vị, dinh dưỡng trên 100 g, nhóm, ⭐, cách mua); `list_meal_profiles` (hồ sơ còn sống: id, tên hiển thị, các trường nhập và **mục tiêu đã tính**: mức tối thiểu, TDEE, ★ ngày, mục tiêu tuần, protein, chất béo, carb, ngày dự kiến đạt, đánh giá); `list_meal_plan(profile_id?, from, to)` (≤ 31 ngày, ≤ 2.000 món). Mục tiêu tính bằng bản TypeScript `functions/src/nutrition/energy_plan.ts` của `energyPlan`, kiểm bằng cùng file vector với Dart (AD-35).
  - **Đề xuất** (Chủ hộ, Người ghi không tạm khoá): `propose_meal_plan(profile_id, mode: add | replace, items[{occurred_on, meal, food_id, quantity, cooking?, note?}], note?)`; 1–7 ngày khác nhau, mỗi ngày từ hôm nay (giờ Việt Nam) tới hôm nay + 30, tối đa 60 món `[ASSUMPTION]`; `food_id` và `profile_id` phải là document còn sống; `quantity` > 0. Tạo đúng một document ở `private/{membership_id}/proposals/{id}` như AD-26 với `action: meal_plan`, `target_id = profile_id`, `payload = {mode, items, note}`; tính vào giới hạn 100 đề xuất chờ; hết hạn sau 7 ngày bằng `expireProposals`.
  - **Áp dụng chỉ trong app** bằng use case qua `NutritionWriter` (AD-35), đúng quyền người xác nhận: món mới ID UUID v5 `(proposal_id, chỉ số món)` (thêm vào AD-7), `origin: ai`, `proposal_id`, `status: open`; `replace` xoá mềm các món `status: open`, `unplanned: false` của hồ sơ đó trong đúng các cặp (ngày, bữa) có trong đề xuất, cùng batch. Thực phẩm hay hồ sơ đã bị xoá sau khi đề xuất → màn xem trước báo và chặn Áp dụng. Rồi đổi `status` đề xuất sang `confirmed` (Rules AD-26 sẵn có).
  - Bản app chưa biết `action: meal_plan` bỏ qua đề xuất đó ở S42 (không lỗi); bản có Epic 23 hiện thẻ mở màn xem trước.
  - **Quan sát:** log và `audit_log` mỗi đề xuất ghi `token_id`, công cụ, số ngày, số món, kết quả; không tên món, số lượng, kcal hay cân nặng (AD-35).
  - **Test:** handler trên Emulator qua client của SDK (như Epic 14): cổng tắt, Người xem, ngày ngoài khoảng, Thực phẩm không có, vượt giới hạn, hồ sơ đã xoá; vector chung cho bản TypeScript.

## Consistency Conventions

| Concern | Convention |
| --- | --- |
| Thư mục | Cấp trên theo lớp (`presentation/ domain/ data/ services/ app/`). Trong mỗi lớp dùng **cùng bộ tên tính năng**: `auth`, `household`, `accounts`, `categories`, `transactions`, `recurring`, `installments`, `budgets`, `reports`, `book`, `day_notes`, `templates`, `events`, `nutrition`, `market_prices`, `import_export`, `settings`, `reminders`, `widget`, `quick_entry`, `announcements`, `sync`, `consent`, `ads`, `plan`, `admin` (P3) |
| Tên trong Dart | File `snake_case.dart`. Use case là danh từ hoá động từ (`AddTransaction`), một public `call`. Port là `XxxRepository`; adapter là `FirestoreXxxRepository` / `MemoryXxxRepository` |
| Tên dữ liệu | Collection số nhiều `snake_case`; trường `snake_case`; enum lưu chuỗi `snake_case`; Command `camelCase` động từ; khoá Remote Config `snake_case` |
| Entity, DTO | Entity bất biến (freezed); sealed cho `kind`, `AccountRef`, trạng thái đồng bộ, `Failure`. DTO và mapper chỉ trong `data/firestore/`, mỗi collection đúng một DTO, giữ trường lạ (AD-20) |
| State | Provider viết bằng `@riverpod` (codegen). Mỗi Hộ một `LedgerStore`. Widget đọc bằng `select` khi chỉ cần một phần |
| Lỗi | `Result<T, Failure>`. `Failure`: cần mạng, không đủ quyền, không tìm thấy, xung đột, bị từ chối khi đồng bộ, dữ liệu không hợp lệ, cần đồng ý lại. Thông điệp lấy từ ARB theo loại |
| Chuỗi, định dạng | ARB/gen-l10n `vi` + `en`. Không viết cứng chuỗi hiển thị. Số và ngày qua `intl` theo ngôn ngữ giao diện, tách khỏi `currency` |
| Thời gian | `occurred_on` + `occurred_at` (AD-9). `created_at`, `edited_at`, `deleted_at`, `server_updated_at` trên mọi document sổ |
| Cấu hình | Tính năng, hạn mức, `backend_provider`, `min_app_version`, banner thông báo chung (`announcement_*`, AD-29), quảng cáo (`ads_*`, AD-32, P3) qua `FeatureFlags` (Remote Config). `min_write_schema` ở `config/app` (Firestore, để Rules đọc được) |
| Chất lượng | `very_good_analysis`; test domain trên `memory/`; contract test chung cho adapter và `LedgerWriter`; test Rules trên Emulator; golden test component chính; kiểm ở 360 px và cỡ chữ 200% |
| Bảo mật build | Không secret trong app; secret của Functions nằm trong Secret Manager, mỗi Function một service account quyền tối thiểu; Android dùng `--obfuscate --split-debug-info`; web dùng minify, giữ source map riêng; quét phụ thuộc trong CI |

## Stack

Đã kiểm tra ngày 26/11/2026.

| Name | Version |
| --- | --- |
| Flutter (stable) / Dart | 3.50.1 / 3.14.0 |
| flutter_riverpod / riverpod_annotation / riverpod_generator | 3.5.0 / 4.0.8 / 4.0.10 |
| go_router | 18.1.4 |
| freezed / json_serializable | 4.0.3 / 6.15.2 |
| firebase_core / cloud_firestore / firebase_auth | 5.2.0 / 7.2.0 / 7.1.0 |
| cloud_functions / firebase_storage / firebase_remote_config | 7.1.0 / 14.1.0 / 7.1.0 |
| firebase_crashlytics (Android) / firebase_analytics / firebase_app_check | 6.1.0 / 13.1.0 / 0.5.2 |
| flutter_local_notifications / home_widget / local_auth | 23.0.4 / 0.10.0 / 3.0.2 |
| quick_actions (thêm 07/12/2026: lối tắt biểu tượng app, AD-28; kiểm tra pub.dev 07/12/2026) | 1.1.1 |
| firebase_messaging (thêm 09/12/2026 ở Story 12.3: token Web Push; Story 12.9 dùng lại cho topic thông báo chung, AD-29; kiểm pub.dev 09/12/2026) | 17.1.0 (cùng dòng FlutterFire với firebase_core 5.2.0) |
| uuid / decimal / intl / very_good_analysis | 4.6.0 / 3.2.7 / 0.20.3 / 11.0.0 |
| sqlite3 (thêm 11/12/2026: đọc file sao lưu Money Manager `.mmbak`, Story 9.5; chỉ `lib/data/import_export/`; chốt 15/12/2026, kiểm pub.dev: 3.9.3 tự mang thư viện native qua native-assets hook nên **không cần** `sqlite3_flutter_libs`; trên web nạp `web/sqlite3.wasm` (bản phát hành 3.9.3, ~740 KB) bằng `WasmSqlite3.loadFromUrl` chỉ khi đọc file sao lưu; file mở chỉ-đọc từ byte trong bộ nhớ qua `InMemoryFileSystem`, không ghi ra đĩa; kéo thêm `typed_data` làm phụ thuộc trực tiếp cho `Uint8Buffer`) | 3.9.3 (`typed_data` 1.4.0) |
| flex_color_scheme (thêm 05/12/2026: dựng `ThemeData` từ `FlexScheme`, phụ thuộc `material_ui`, chỉ dùng trong `presentation/theme/`) | 9.0.0 |
| material_symbols_icons / phosphor_flutter (thêm 05/12/2026: icon Rounded toàn app; icon Danh mục duotone, catalog là map hằng trong `presentation/`; Story 4.9: mã Dart của `phosphor_flutter` 2.1.0 không biên dịch với Dart 3.14, nên chỉ dùng gói cho font `PhosphorDuotone` và dựng `IconData` hằng từ mã điểm của gói) | 4.2960.0 / 2.1.0 |
| Cloud Functions: Node.js / TypeScript | 24 / 6.0.3 |
| firebase-functions / firebase-admin | 7.4.0 / 14.5.1 |
| @modelcontextprotocol/sdk / zod (functions, thêm 06/12/2026: máy chủ MCP, AD-26) | 1.32.2 / theo peer của SDK (^3.25 hoặc ^4) |
| fast-xml-parser (functions, thêm 08/12/2026: đọc feed XML giá vàng, tỷ giá, AD-31; HTTP dùng `fetch` có sẵn của Node 24) | ghim ở Story 16.3 `[ASSUMPTION]` |
| firebase-tools / @firebase/rules-unit-testing | 15.37.0 / 6.0.0 |
| google_mobile_ads (thêm 11/12/2026 cho P3, AD-32: AdMob native, banner, interstitial, rewarded có SSV, API consent; chỉ `services/impl/ads/`; kiểm pub.dev 11/12/2026, phát hành 09/12/2026, cần Flutter ≥ 3.38.1; kiểm lại khi làm Story 17.1) | 9.3.0 |

## Structural Seed

### Triển khai và môi trường

```mermaid
flowchart LR
  subgraph Clients
    AND[App Android]
    WEB[Bản web PWA — Android, iPhone Safari, máy tính]
  end
  subgraph CF[Cloudflare]
    WSA[Workers Static Assets: bản web, website công khai, app-ads.txt, trang xoá tài khoản]
    DNS[Registrar + DNS + Email Routing]
  end
  subgraph GCP[Firebase prod — asia-southeast1, Blaze]
    AUTH[Firebase Auth]
    FSDB[(Firestore default)]
    FN[Cloud Functions TS — Commands]
    ST[(Cloud Storage — ảnh)]
    RC[Remote Config]
    OBS[Crashlytics + Analytics + FCM + Cloud Monitoring]
    BK[(Sao lưu 14 ngày + PITR 7 ngày)]
  end
  DEV[Firebase dev — cùng cấu trúc, Emulator Suite cho CI]
  CI[GitHub Actions] -->|build web| WSA
  CI -->|AAB| PLAY[Google Play — track thử nghiệm]
  CI -->|deploy rules, functions| GCP
  AND & WEB --> AUTH
  AND & WEB <-->|cache offline + listener delta| FSDB
  AND & WEB -->|callable, cần mạng| FN
  AND & WEB --> ST
  FN --> FSDB
  FSDB --> BK
  WEB --- WSA
```

### Đường dẫn Firestore

```text
config/app                                  min_write_schema, market_prices_enabled (chỉ máy chủ ghi)
market_prices/latest                        ảnh chụp giá vàng và tỷ giá (chỉ máy chủ ghi; người đã đăng nhập đọc; AD-31)
consents/{id}                               bằng chứng đồng ý (chỉ máy chủ ghi)
audit_log/{id}                              nhật ký Command (chỉ máy chủ ghi)
mcp_tokens/{token_id}                       token MCP (chỉ máy chủ ghi; AD-26)
mcp_oauth_{clients|requests|codes|grants}/{id}   trạng thái OAuth của MCP (chỉ máy chủ ghi; AD-26)
entitlements/{id}                           nguồn quyền lợi Gói: store, grant, promo (P3; chỉ máy chủ ghi, chủ đọc; AD-33)
promo_batches/{batch_id} · promo_codes/{code_hmac} · promo_redemptions/{id}   mã ưu đãi (P3; chỉ máy chủ; AD-33)
revenuecat_events/{event_id}                sự kiện webhook đã xử lý (P3; chỉ máy chủ; AD-33)
admin_stats_daily/{YYYY-MM-DD} · admin_user_meta/{uid} · fraud_flags/{id}   thống kê và dấu hiệu gian lận (P3; chỉ máy chủ, đọc qua Command quản trị; AD-34)
reward_tickets/{ticket_id}                  vé video có thưởng (P3; chỉ máy chủ ghi, người tạo đọc; AD-32)
reward_transactions/{transaction_id}        `transaction_id` SSV đã dùng (P3; chỉ máy chủ; AD-32)
users/{uid}                                 hồ sơ, ngôn ngữ, cỡ chữ, màn mở đầu, màu Thu/Chi, theme_scheme, category_icon_style
users/{uid}/devices/{deviceId}              token Web Push, cài đặt nhắc theo thiết bị, announcements_enabled (web, AD-29)
users/{uid}/note_suggestions/{id}
users/{uid}/activity/{YYYY-MM}              dấu ngày dùng: days, platforms (P3; chính người đó ghi; AD-34); users/{uid}.last_active_on
households/{hid}                            tên, owner_uid (bản sao do Command ghi), deleted_at
households/{hid}/server/plan                Gói (chỉ máy chủ ghi)
households/{hid}/server/ai_usage/{yyyy-mm-dd}   Lượt AI đã dùng + `bonus` từ video có thưởng (P3, chỉ máy chủ ghi; AD-32)
households/{hid}/settings/{period|display|currency|integrations|nutrition}   Chủ hộ ghi (integrations: mcp_enabled; currency: auto_apply_market_prices; nutrition: enabled, consent_id, ai_enabled — AD-35)
households/{hid}/members/{uid}              AD-23
households/{hid}/memberships/{membership_id}   uid, status (chỉ Command ghi; Rules tra pf:{m})
households/{hid}/invites/{id}
households/{hid}/accounts/{id}              Tài khoản tiền chung, kể cả Quỹ chung
households/{hid}/account_groups/{id}
households/{hid}/categories/{id}            icon: khoá trong catalog icon Danh mục của app (string ≤ 40) hoặc null; replaced_by khi đã xoá (AD-27)
households/{hid}/currencies/{code}          Tiền tệ phụ + tỷ giá hiện hành; Loại vàng (code = XAU-<CHI|LUONG|GRAM>-<uuid>, kind: gold; AD-31)
households/{hid}/transactions/{id}          Thu/Chi chung + Chuyển khoản có phía chung hoặc liên người (pf:{membership_id}); Thu/Chi ở cả hai vùng có thể mang event_id (AD-30)
households/{hid}/attachments/{id}
households/{hid}/history/{id}
households/{hid}/recurring_rules/{id}
households/{hid}/installment_plans/{id}
households/{hid}/templates/{id}
households/{hid}/budgets/{id}               ID = UUID v5 (category_id, nhãn Kỳ)
households/{hid}/day_notes/{id}
households/{hid}/events/{id}                Đám tiệc (AD-30)
households/{hid}/event_guests/{id}          Khách mời của Đám tiệc, có event_id (AD-30)
households/{hid}/nutrition_foods/{id}       Thực phẩm của Hộ (AD-35)
households/{hid}/nutrition_profiles/{id}    Hồ sơ ăn uống, membership_id? (AD-35)
households/{hid}/nutrition_plan_items/{id}  món trong Thực đơn: profile_id, occurred_on, meal, food_id (AD-35)
households/{hid}/nutrition_weights/{id}     nhật ký cân: profile_id, occurred_on (AD-35)
households/{hid}/nutrition_shopping_ticks/{id}   dấu "Đã mua", ID UUID v5 (range_key, food_id) (AD-35)
households/{hid}/private/{membership_id}    default_receiving_fund_id
households/{hid}/private/{membership_id}/{accounts|account_groups|transactions|transfer_sides|attachments|history|recurring_rules|templates}/{id}
households/{hid}/private/{membership_id}/currencies/{code}   Loại vàng riêng (mã vàng; chỉ chủ vùng; AD-31)
households/{hid}/private/{membership_id}/proposals/{id}   đề xuất từ AI (máy chủ tạo; chủ vùng đổi trạng thái; AD-26; action meal_plan: AD-36)
```

### Thực thể chính

```mermaid
erDiagram
  USER ||--o{ MEMBER : "là"
  HOUSEHOLD ||--o{ MEMBER : "có"
  HOUSEHOLD ||--o{ INVITE : "phát"
  HOUSEHOLD ||--o{ ACCOUNT : "có"
  ACCOUNT_GROUP ||--o{ ACCOUNT : "gom"
  HOUSEHOLD ||--o{ CATEGORY : "có"
  CATEGORY ||--o{ CATEGORY : "cha-con"
  ACCOUNT ||--o{ TRANSACTION : "account_id / to_account_id"
  CATEGORY ||--o{ TRANSACTION : "Thu/Chi"
  TRANSACTION ||--o| TRANSACTION : "fee_of"
  TRANSACTION ||--o{ ATTACHMENT : "ảnh"
  TRANSACTION ||--o{ HISTORY : "Lịch sử sửa"
  TRANSACTION ||--o| INSTALLMENT_PLAN : "Trả góp"
  RECURRING_RULE ||--o{ TRANSACTION : "sinh (UUID v5)"
  MEMBER ||--o{ PRIVATE_FUND : "sở hữu theo membership_id"
  PRIVATE_FUND ||--o{ TRANSFER_SIDE : "Quỹ thật của pf"
  TRANSACTION ||--o| TRANSFER_SIDE : "phía Tài khoản riêng"
  CATEGORY ||--o{ BUDGET : "theo Kỳ"
  HOUSEHOLD ||--o{ DAY_NOTE : "có"
  USER ||--o{ CONSENT : "đồng ý"
  HOUSEHOLD ||--o{ EVENT : "Đám tiệc"
  EVENT ||--o{ EVENT_GUEST : "Khách mời (event_id)"
  EVENT ||--o{ TRANSACTION : "Thu/Chi gắn (event_id)"
  HOUSEHOLD ||--o{ CURRENCY : "Tiền tệ phụ, Loại vàng"
  CURRENCY ||--o{ ACCOUNT : "currency (mã ISO hoặc mã vàng)"
  MARKET_PRICES ||..o{ CURRENCY : "gợi ý giá (price_key, mã ISO)"
  HOUSEHOLD ||--o{ NUTRITION_FOOD : "Thực phẩm"
  HOUSEHOLD ||--o{ NUTRITION_PROFILE : "Hồ sơ ăn uống"
  MEMBER ||--o| NUTRITION_PROFILE : "membership_id (tuỳ chọn)"
  NUTRITION_PROFILE ||--o{ NUTRITION_PLAN_ITEM : "profile_id"
  NUTRITION_FOOD ||--o{ NUTRITION_PLAN_ITEM : "food_id"
  NUTRITION_PROFILE ||--o{ NUTRITION_WEIGHT : "profile_id"
  NUTRITION_FOOD ||--o{ NUTRITION_SHOPPING_TICK : "food_id + range_key"
```

### Cây mã nguồn khởi đầu

```text
lib/
  app/            bootstrap (Firebase, ErrorReporter, đồng ý, semantics web), DI, router, flavor
  presentation/   <feature>/ màn hình, widget, provider
  domain/         <feature>/ entities, usecases, ports
                  money/ (AD-10), period/ (AD-9), reports/ (hàm thuần AD-2, AD-11), ledger/ (port LedgerWriter, LedgerStore)
                  nutrition/ (hàm thuần công thức, port NutritionWriter, NutritionRepository; AD-35)
  data/
    firestore/    ledger_writer/ + outbox/ (AD-20), sync/ (AD-21), <feature>/ DTO, mapper, repository
    memory/       adapter cho test
  services/       interface: auth, error_reporter, analytics, feature_flags, notifications, widget, push, ads (P3)
    impl/         Firebase, Crashlytics + interop web, local notifications, home_widget, ads/ (AdMob, P3)
  l10n/           app_vi.arb, app_en.arb
web/              service worker (vỏ app + Web Push: nhắc, thông báo chung)
functions/        TypeScript: src/commands/ (createHousehold, redeemInvite, changeRole, removeMember,
                  leaveHousehold, transferOwnership, deleteHousehold, deleteAccount, recordConsent, sendDueReminders,
                  setAnnouncementTopic, createMcpToken, revokeMcpToken, approveMcpAuthorization; P3: startRewardedAd, applyEntitlement, redeemCode, admin*), src/plan/ (effectivePlan, revenueCatWebhook, expireEntitlements; AD-33), src/admin/ (stats, fraud, aggregateAdminStats; AD-34), src/ads/ (HTTP function `admobRewardCallback`, AD-32), src/mcp/ (server, auth, read, propose; HTTP function `mcp`, AD-26),
                  src/market-prices/ (refreshMarketPrices; sources/ mỗi nguồn một adapter; AD-31),
                  src/nutrition/ (energy_plan.ts bản TS của công thức; purgeNutritionProfile; AD-35, AD-36)
firestore.rules · storage.rules · test/rules/   test Rules trên Emulator
tool/admin/       set_admin_claim.ts (P3, AD-34; chạy trên prod là việc "Ask Vuong")
```

## Capability → Architecture Map

| Capability / Area | Lives in | Governed by |
| --- | --- | --- |
| Đăng nhập, khoá app (FR-1, FR-2) | `auth`, `settings`; Firebase Auth (popup trên web); `local_auth`/PIN | AD-15, AD-18 |
| Hộ, Lời mời, Vai trò, vòng đời, trẻ em (FR-3..FR-6, FR-47) | `household`; các Command Thành viên | AD-5, AD-6, AD-23 |
| Tài khoản tiền, thẻ, vay, tài sản, Chuyển khoản tính như Chi, tiền tệ (FR-7..FR-11, FR-50) | `accounts`; `domain/money`, `domain/reports` | AD-2, AD-10, AD-11 |
| Danh mục, Quỹ chung, Tài khoản riêng (FR-12, FR-13) | `categories`, `accounts`; vùng riêng | AD-3, AD-4, AD-22, AD-27 |
| Ghi, sao chép, sửa hàng loạt, Lịch sử sửa, Mẫu, gợi ý ghi chú (FR-14..FR-16, FR-51, FR-52) | `transactions`, `templates`; `LedgerWriter` | AD-8, AD-12, AD-20, AD-25 |
| Định kỳ, Trả góp (FR-17, FR-53) | `recurring`, `installments` | AD-7, AD-13, AD-8 |
| Ảnh hoá đơn (FR-19) | `transactions` + service tải ảnh; Storage | AD-19 |
| Offline, đồng bộ, web (FR-20, FR-21) | `sync`; `web/` service worker | AD-2, AD-20, AD-21, AD-18 |
| Widget Android (FR-22) | `widget`; `home_widget` (chỉ đọc, mở form) | AD-1, AD-15, AD-28 |
| Lối tắt ghi nhanh: thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app, `shortcuts` bản web, nút "Ghi ngay" của nhắc (FR-22, FR-56) | `quick_entry`, `reminders`; `flutter_local_notifications`, `quick_actions`, `TileService` và receiver Kotlin, `web/manifest.json` | AD-1, AD-15, AD-28 |
| Kỳ, báo cáo, xu hướng, Sổ, Carry-over, ghi chú ngày, Ngân sách (FR-23..FR-26, FR-54, FR-55) | `reports`, `book`, `budgets`, `day_notes` | AD-2, AD-9, AD-10, AD-11 |
| Nhắc ghi sổ (FR-56); nhắc định kỳ, cảnh báo Ngân sách (FR-28, FR-29, P2) | `reminders`; Android cục bộ, web `sendDueReminders` | AD-5, AD-15 |
| Nhập, xuất, xoá dữ liệu, khôi phục từ file (FR-30, FR-31, FR-49, FR-57) | `import_export`; `deleteAccount`, `deleteHousehold`; đọc `.mmbak` bằng `sqlite3` ở `data/import_export/` | AD-15, AD-25, AD-5, AD-16 |
| Đồng ý, chính sách, quyền dữ liệu (CR-1..CR-10) | `consent`; `recordConsent`; website công khai (FR-48) | AD-24, AD-17, AD-16 |
| Ngôn ngữ, định dạng, cỡ chữ (FR-43..FR-45, NFR-11) | `l10n/`, `settings`, gốc app | Conventions, AD-18 |
| Chủ đề màu (FR-25) | `presentation/theme` + `users/{uid}.theme_scheme` + port `ThemeEntitlement` (adapter P1–P2 luôn Miễn phí) | AD-1, AD-3; P3: AD-5, AD-6 |
| Màu icon Danh mục (FR-25, Story 4.21) | `presentation/categories` (họ màu trong catalog icon) + `users/{uid}.category_icon_style` (`by_category` \| `by_kind` \| `mono`; client ghi một trường, merge, như `theme_scheme`; Rules chỉ nhận ba giá trị; giá trị lạ → app hiện `by_category`, không xoá) | AD-3, AD-6 |
| Cấu hình từ xa (FR-36) | `services/feature_flags` | AD-14 |
| Thông báo chung: topic FCM, banner đầu Sổ, route ưu đãi (FR-61) | `announcements`; `firebase_messaging`, `services/feature_flags`, `web/` service worker, Command `setAnnouncementTopic` | AD-29, AD-5, AD-15, AD-17, AD-18 |
| Quan sát (NFR-8, NFR-10) | `services/error_reporter`, Cloud Monitoring | AD-17, AD-15 |
| Luồng làm quen (FR-32, P2), Tách Giao dịch (FR-18, P2) | `household`, `transactions` | AD-8, Deferred |
| Đám tiệc, Khách mời, Tiền mừng, tổng kết, nhập/xuất Excel của Đám tiệc (FR-62..FR-65) | `events`; `LedgerWriter`; `domain/events/` (hàm thuần); `import_export` | AD-2, AD-3, AD-11, AD-15, AD-20, AD-25, AD-30 |
| Tài khoản vàng, Loại vàng, giá quy đổi, giá thị trường tự động (FR-66..FR-68) | `accounts`, `market_prices`; `domain/money/` (`marketRateToMain`, `effectiveRate`, đổi đơn vị); `refreshMarketPrices` | AD-5, AD-6, AD-10, AD-11, AD-15, AD-31 |
| Ăn uống: hồ sơ, Thực phẩm, Thực đơn, Hôm nay, Đi chợ, cân nặng, bảng tuần, nhập Excel (FR-72..FR-78) | `nutrition`; `NutritionStore`, `NutritionWriter`; `domain/nutrition/` (hàm thuần); `import_export` (xlsx_reader); `recordConsent`, `purgeNutritionProfile` | AD-5, AD-6, AD-7, AD-11, AD-12, AD-15, AD-21, AD-24, AD-25, AD-35 |
| Thực đơn từ AI qua MCP (FR-79) | `src/mcp/` công cụ Ăn uống + `src/nutrition/energy_plan.ts`; use case áp dụng qua `NutritionWriter` | AD-26, AD-35, AD-36 |
| Kết nối AI qua MCP (FR-58..FR-60, P1) | HTTP function `mcp` + Command token + use case xác nhận qua LedgerWriter | AD-5, AD-6, AD-20, AD-26 |
| Gói, Trợ lý AI (FR-33, FR-34, FR-37..FR-42, P3) | Command + adapter `services/impl` | AD-5, AD-6, AD-24; chi tiết ở Deferred |
| Nguồn quyền lợi Gói, mã ưu đãi (FR-33, FR-34, FR-69, FR-70, P3; Epic 18) | `plan`: `effectivePlan` (Dart + TS), `households/{hid}/server/plan`, Command `applyEntitlement`, `redeemCode`, job `expireEntitlements`, HTTP `revenueCatWebhook` | AD-5, AD-6, AD-33 |
| Trang quản trị, thống kê, dấu hiệu gian lận (FR-71, CR-11, P3; Epic 18) | `admin` (route `/admin` bản web), Command `admin*`, job `aggregateAdminStats`, script `tool/admin/set_admin_claim.ts` | AD-5, AD-6, AD-17, AD-34 |
| Quảng cáo Gói Miễn phí, video có thưởng (FR-35, FR-40, P3; Epic 17) | `ads`: port `AdsService` + adapter `services/impl/ads/`, hàm thuần `domain/ads/`, khoá `ads_*` của `FeatureFlags`; Command `startRewardedAd`, HTTP function `admobRewardCallback` | AD-1, AD-5, AD-15, AD-17, AD-24, AD-32 |

## Deferred

| Hạng mục | Lý do để sau / khi nào quyết |
| --- | --- |
| ~~Mô hình entitlement, webhook RevenueCat~~ Command bị giới hạn bởi Gói; quyền dùng chủ đề màu trả phí của một Người dùng khi Gói áp cho Hộ (FR-25) `[ASSUMPTION: mặc định là Hộ đang mở có Gói trả phí]` | Mô hình entitlement và webhook đã chốt 11/12/2026 ở AD-33 (nguồn `store` · `grant` · `promo`, đi theo người nhận). Còn để sau: màn mua (FR-33), Command bị giới hạn bởi Gói; quyết cùng epic Gói trả phí |
| Xuất Analytics sang BigQuery / Looker Studio cho trang quản trị | Sau P3, khi link GA4 (AD-34) không đủ |
| Trợ lý AI: nhà cung cấp, mô hình, đếm Lượt AI, lưu hội thoại | P3; đi qua Command (AD-5). Cần đo chi phí trên bộ hoá đơn VN thật |
| ~~Quảng cáo AdMob~~ | Đã chốt 11/12/2026 ở AD-32 (port `AdsService`, hàm tần suất thuần, khoá Remote Config, SSV qua Command). Còn để sau: hình dạng đầy đủ của `ai_usage` (chốt cùng Trợ lý AI); quảng cáo cá nhân hoá (PRD Q-ADS-1); Advertising ID (PRD Q-ADS-2); form UMP khi phát hành ngoài VN |
| Thư viện Excel (`.xlsx` trên máy) | Package `excel` không cập nhật từ 8/2024. Chọn trong story FR-30/FR-31/FR-57; AD-15, AD-25 không đổi |
| ~~Phiên bản `sqlite3` và cách nạp WASM trên web~~ | Đã chốt 15/12/2026 ở bảng Stack (Story 9.5) |
| ~~Nguồn tỷ giá (chỉ nhập tay hay có gợi ý tự động)~~ | Đã chốt 08/12/2026 ở AD-31: hàm máy chủ lấy giá vào ảnh chụp chung, Chủ hộ áp dụng. Nguồn đã chọn (Vuong xác nhận 08/12, PRD Q-GOLD-1): Vietcombank + ExchangeRate-API dự phòng; SJC + một nơi bán dự phòng; Story 16.3 kiểm điều khoản từng nguồn trước khi bật trên `prod` |
| Ăn uống: cửa sổ tải dữ liệu, outbox riêng, Lịch sử sửa, đồng bộ Health Connect/thiết bị đeo, cơ sở dữ liệu thực phẩm có sẵn | Ngoài P1 (AD-35 tải toàn bộ, không outbox); xem lại khi một Hộ vượt 20.000 món hoặc có yêu cầu |
| Lưu Dòng tách (FR-18) | P2; giữ AD-8 (không thêm `kind`) |
| App iOS, Sign in with Apple, widget iOS | P3 |
| Đọc thông báo ngân hàng, Casso/SePay | Backlog; Giao dịch tự động vào hàng chờ, đi qua Command |
| Adapter SQLite/Drift hoặc BigQuery cho báo cáo | Chỉ khi báo cáo trên bộ nhớ không đủ (vượt NFR-5); AD-2 đã giữ đường |
| Tần suất `sendDueReminders` | Story FR-56; không ảnh hưởng hợp đồng dữ liệu |
| Thời hạn giữ bằng chứng đồng ý tối thiểu sau khi xoá tài khoản; quy trình báo lộ lọt theo NĐ 356 | Câu hỏi mở cho chủ sản phẩm (pháp lý). Chốt trước phát hành P1; nơi lưu đã chốt ở AD-24 |
