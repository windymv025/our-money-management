# Epic 2 Context: Một Hộ chung, đúng người đúng quyền

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Minh tạo Hộ, mời Lan qua Zalo, Lan vào bằng bản web trên iPhone; mỗi người chỉ làm được đúng việc của Vai trò mình, và quyền này được áp ở máy chủ chứ không chỉ ở giao diện. Epic dựng mô hình Hộ, Thành viên và Vai trò: Security Rules theo Vai trò kèm test Emulator, sáu Command Hộ/Thành viên, và `memberships` làm nền cho Quỹ riêng (Epic 6). Thay đổi của Hộ hiện trên máy kia trong vài giây và xem được khi mất mạng. Epic này chưa có sổ (Epic 3); xoá Hộ và xoá tài khoản thuộc Epic 5.

## Stories

- Story 2.1: Tạo Hộ đầu tiên
- Story 2.2: Quyền theo Vai trò ở giao diện và máy chủ
- Story 2.3: Mời Thành viên bằng link hoặc mã
- Story 2.4: Nhận Lời mời và vào Hộ
- Story 2.5: Thuộc nhiều Hộ và chuyển qua lại
- Story 2.6: Đổi Vai trò và chuyển quyền Chủ hộ
- Story 2.7: Xoá Thành viên và rời Hộ
- Story 2.8: Dữ liệu Hộ đồng bộ nhanh và xem được khi mất mạng

## Requirements & Constraints

- **Tạo Hộ:** nhập tên, ngày bắt đầu Kỳ (1–28, mặc định 1), Tiền chính (mặc định VND); người tạo thành Chủ hộ. Hộ mới có sẵn bộ Danh mục mặc định theo ngôn ngữ của người tạo: bộ mặc định của Money Manager bản tiếng Việt (hoặc tiếng Anh), thêm Danh mục "Phí". Bộ này lưu như dữ liệu thường và không dịch lại khi đổi ngôn ngữ.
- **Bảng quyền**, áp ở cả giao diện lẫn máy chủ (Có / Không):

  | Vai trò | Đọc sổ | Ghi Giao dịch | Quản lý Tài khoản tiền, Quỹ chung, Danh mục | Tạo, sửa Quỹ riêng của mình | Mời, xoá Thành viên | Mua Gói |
  | --- | --- | --- | --- | --- | --- | --- |
  | Chủ hộ | Có | Có | Có | Có | Có | Có |
  | Người ghi | Có | Có | Không [ASSUMPTION] | Có | Không | Có |
  | Người ghi tạm khoá | Có | Không | Không | Không | Không | Có |
  | Người xem | Có | Không | Không | Không | Không | Không |

- Thao tác vượt quyền bị máy chủ từ chối kể cả khi client bị can thiệp. Người ngoài Hộ không đọc được bất kỳ dữ liệu nào của Hộ.
- **Lời mời:** dạng link hoặc mã, Vai trò định sẵn (Người ghi hoặc Người xem), gửi qua bất kỳ kênh nào. Mã ngẫu nhiên ≥ 128 bit, hết hạn sau 7 ngày [ASSUMPTION], chỉ dùng một lần, Chủ hộ thu hồi được. Giới hạn số lần thử sai (bị chặn tạm thời). Người đã là Thành viên `active` dùng lại Lời mời của chính Hộ đó thì không tạo Thành viên thứ hai. Ở P1 chưa áp giới hạn Gói (P3) và chưa có Thành viên trẻ em (P2).
- **Nhiều Hộ:** một người thuộc được nhiều Hộ nhưng mỗi lúc chỉ xem một Hộ; mở lại app thì vào Hộ dùng gần nhất.
- **Vòng đời Thành viên:**
  - Chủ hộ đổi được Vai trò giữa Người ghi và Người xem.
  - Chuyển quyền Chủ hộ: người nhận thành Chủ hộ, Chủ hộ cũ thành Người ghi [ASSUMPTION].
  - Chủ hộ xoá được Thành viên; Thành viên tự rời được Hộ. Chủ hộ còn Thành viên khác thì phải chuyển quyền trước khi rời. Hộ chỉ còn một người thì không có nút "Rời Hộ" (xoá Hộ ở Epic 5).
  - Giao dịch của người đã rời hoặc bị xoá vẫn giữ và vẫn hiện tên Người tạo.
  - Quỹ riêng của người rời hoặc bị xoá bị **xoá hẳn**, không ai khôi phục được, kể cả chính người đó. Quyết định này thay câu "lưu trữ ẩn danh" còn sót trong EXPERIENCE. Vào lại Hộ là một lần vào mới: Quỹ riêng cũ không quay lại.
- **Đồng bộ:** khi cả hai máy có mạng, thay đổi hiện trên máy kia trong ≤ 5 giây ở 95% lần đo (môi trường `dev`), không cần kéo làm mới.
- **Offline:** đã mở Hộ một lần lúc có mạng thì khi mất mạng vẫn vào được Hộ, xem được Thành viên, Danh mục và cài đặt Hộ. Thao tác cần mạng báo "Cần mạng…" kèm "Thử lại" thay vì treo.

## Technical Decisions

- **Command** (TypeScript, callable, tên `camelCase`, viết qua `defineCommand`, **cần mạng**): `createHousehold`, `redeemInvite`, `changeRole`, `transferOwnership`, `removeMember`, `leaveHousehold`.
  - Mọi thay đổi Thành viên đều đi qua Command. Client không bao giờ tự phong Chủ hộ bằng cách ghi trực tiếp.
  - Mỗi Command đặt `server_updated_at` và ghi một dòng `audit_log`, không kèm dữ liệu nhạy cảm.
  - Không trigger Firestore nào chứa nghiệp vụ.
- **Đường dẫn dữ liệu:**
  - `households/{hid}`: tên, `owner_uid` (chỉ là bản sao do Command ghi), `deleted_at`.
  - `households/{hid}/settings/{period|display|currency}`: Chủ hộ ghi.
  - `households/{hid}/members/{uid}`, `households/{hid}/memberships/{membership_id}` (`uid`, `status`).
  - `households/{hid}/invites/{id}`, `households/{hid}/categories/{id}`.
  - Vùng riêng: `households/{hid}/private/{membership_id}/…`.
- **`members/{uid}`:**
  - Chỉ Command ghi: `status: active | left | removed`, `membership_id`, `role`, `write_locked`, `is_child`.
  - Chính Thành viên tự ghi, Rules giới hạn theo từng trường: `display_name`, `accepts_private_transfers`, `private_receiving_currency`.
  - `display_name` giữ lại sau khi rời Hộ.
  - Mỗi lần vào Hộ (tạo Hộ hoặc nhận Lời mời) sinh `membership_id` mới và một document `memberships/{membership_id}`, chỉ Command ghi.
- **Rules:**
  - Chỉ kiểm vai trò, sở hữu và toàn vẹn dữ liệu; không chứa nghiệp vụ. Mặc định từ chối.
  - "Là Thành viên" nghĩa là `members/{auth.uid}` tồn tại, `status == active` và Hộ chưa bị xoá.
  - Vai trò chỉ đọc từ `members/{uid}.role`, không bao giờ từ `owner_uid`.
  - `members` (trừ trường tự ghi) và `memberships` chỉ máy chủ ghi. `invites`: chỉ Chủ hộ tạo, đọc, thu hồi.
  - Membership đã kết thúc thì bị từ chối mọi lần đọc và ghi.
  - Mỗi rule có test trên Emulator. Story 2.2 tạo helper test theo Vai trò để các collection sau dùng lại.
- **Chính sách quyền:** một hàm thuần trong `domain/household/` trả quyền theo Vai trò, có unit test phủ đủ 4 × 6 ô của bảng. Giao diện dùng hàm này; Rules và Command áp cùng bảng ở máy chủ.
- **`transferOwnership`:** đổi Vai trò của cả hai người và `owner_uid` trong **một giao dịch Firestore**. Hai lần chuyển quyền gửi gần như cùng lúc không bao giờ tạo ra hai Chủ hộ; trường hợp này phải có test.
- **`removeMember` / `leaveHousehold`:** đặt `status`, kết thúc membership và xoá hẳn `private/{membership_id}`. Trước khi xoá cứng phải ghi xác ghi (`deleted_at` + `server_updated_at`) để máy khác thấy.
- **ID:** UUID v7 do app sinh, kể cả `hid`. Không dùng auto-ID của Firestore, liên kết bằng ID dạng chuỗi.
- **Dữ liệu trên máy:** đọc từ cache Firestore persistent. Khi bị xoá khỏi Hộ, dọn dữ liệu Hộ đó bằng `terminate` + `clearPersistence`, chỉ sau khi outbox của các Hộ khác đã trống. Không bao giờ âm thầm bỏ thay đổi chưa đồng bộ.
- **Trạng thái đồng bộ:** đọc từ cổng đếm thay đổi chờ đồng bộ, ở epic này luôn bằng 0.

## UX & Interaction Patterns

- **Màn của epic:**
  - S3 Tạo Hộ, có lối "Tôi có mã mời"; thay màn tạm "Chưa có Hộ" của Epic 1.
  - S4 Nhận Lời mời; S9 `household-switcher`; S20 hub tab Hộ.
  - S21 Thành viên & Lời mời; S22 Chi tiết Thành viên.
- **Khung điều hướng:**
  - compact/medium: `household-switcher` và `role-chip` nằm trên `top-app-bar`. expanded: nằm ở đầu `sidebar-nav`.
  - Cả app chỉ có một switcher. `role-chip` chỉ để đọc ("Chủ hộ" / "Người ghi" / "Người xem"); ở cỡ chữ lớn chip xuống dòng.
  - Switcher liệt kê các Hộ kèm Vai trò; cuối danh sách có "Tạo Hộ mới" (→ S3) và "Tham gia bằng mã" (→ S4). Đổi Hộ thì cả app đổi theo.
- **Hiển thị theo Vai trò:**
  - Người xem: các nút [+], ghi nhanh, hàng Mẫu, sửa/xoá/chọn nhiều bị **ẩn**, không hiện mờ; bottom-nav còn 4 ô.
  - Người ghi: không có nút quản lý Thành viên, Tài khoản tiền, Danh mục; Cài đặt Hộ hiện ở chế độ chỉ đọc.
- **Hộ mới:** Home có Period card số 0 và empty-state "Chưa có Tài khoản tiền". Chủ hộ thấy thêm nút "Tạo Tài khoản tiền"; người khác thấy "Chủ hộ chưa tạo Tài khoản tiền".
- **Hub S20** (mobile), theo thứ tự: Thành viên & Lời mời · Cài đặt Hộ · Tài khoản tiền · Quỹ · Danh mục · Mẫu giao dịch · Giao dịch định kỳ · Thùng rác · Cài đặt. Chỉ hiện mục đã có màn. Desktop vào qua sidebar "Household & members".
- **S21:**
  - Tạo Lời mời: "Tạo Lời mời" → chọn Vai trò → hiện link + mã → mở bảng chia sẻ của hệ thống.
  - Danh sách Lời mời đang chờ hiện hạn còn lại và nút "Thu hồi".
  - Cuối màn có "Rời Hộ". S22 có đổi Vai trò, xoá Thành viên và "Chuyển quyền Chủ hộ".
  - Mọi thao tác này xác nhận qua `confirm-dialog` nêu hậu quả. Hộp thoại rời Hộ nhắc Quỹ riêng sẽ bị xoá hẳn và nên xuất file trước.
- **Luồng link mời:**
  - Chưa đăng nhập: S1 → S2 (lần đầu) → S4, giữ link mời suốt luồng.
  - Trên Safari iPhone, vào Hộ xong hiện S5 một lần.
  - Lời mời hết hạn, đã dùng hoặc bị thu hồi: nêu đúng lý do và "Hỏi Chủ hộ gửi Lời mời mới". Mã gõ sai: "Mã không đúng hoặc đã hết hạn" và cho nhập lại.
- **Vai trò đổi khi đang mở app:** giao diện đổi ngay và hiện snackbar "Vai trò của bạn giờ là <Vai trò>". Form đang mở ở lại với dải "Bạn không còn quyền ghi — không lưu được", nút Lưu tắt, nội dung giữ tới khi người dùng đóng.
- **Bị xoá hoặc vừa rời Hộ:** ở lần đồng bộ kế tiếp hiện "Bạn không còn trong Hộ <tên>". Nếu còn thay đổi chưa đồng bộ thì nêu số, cho "Xuất ra file" hoặc "Bỏ". Sau xác nhận, dọn dữ liệu Hộ đó và chuyển sang Hộ khác hoặc S3.
- **Offline:**
  - `offline-banner` trung tính "Offline · sẽ đồng bộ khi có mạng", tự ẩn khi có mạng lại; trình đọc màn hình thông báo một lần mỗi lần đổi.
  - Chỗ trạng thái đồng bộ (cuối sidebar, đầu Home) ẩn khi bằng 0 và không bao giờ hiện "đã cập nhật tất cả".
  - Thay đổi của người khác hiện lên không kèm thông báo trong app.

## Cross-Story Dependencies

- **Dựa trên Epic 1:**
  - đăng nhập, đồng ý (S2), khung điều hướng;
  - `Result<T, Failure>` (gồm `Failure` cần mạng, không đủ quyền), helper UUID v7;
  - khuôn `defineCommand` + `audit_log` và bộ test Rules (1.2b);
  - cổng đếm thay đổi chờ đồng bộ và luồng dọn dữ liệu khi đăng xuất (1.8);
  - S5 (1.9).
- **Thứ tự trong epic:**
  - 2.1 làm trước (S3, `createHousehold`, Rules nền).
  - 2.2 cung cấp hàm quyền và helper test theo Vai trò cho 2.3–2.7 và các epic sau.
  - 2.4 cần Lời mời của 2.3. 2.5 dẫn tới S3 và S4.
  - 2.7 cần `transferOwnership` của 2.6 (Chủ hộ phải chuyển quyền trước khi rời).
  - 2.8 phủ lên các thay đổi Hộ của cả epic.
- **Phía sau:**
  - Epic 3 thêm sổ, `LedgerWriter`, outbox và domain Kỳ; trước đó Period card trên Home chỉ hiện số 0.
  - Epic 5: `deleteHousehold`, `deleteAccount`. Epic 6: Quỹ riêng dùng `memberships` và vùng `private/{membership_id}`.
  - Thành viên trẻ em và giới hạn Gói: P2/P3.
