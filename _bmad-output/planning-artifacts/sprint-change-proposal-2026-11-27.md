---
title: Sprint Change Proposal — vá R1–R7 (Epic 1–3)
date: 2026-11-27
status: approved — Vương duyệt 27/11/2026; đã áp vào prd.md, ARCHITECTURE-SPINE.md, epics.md, sprint-status.yaml
mode: batch
trigger: implementation-readiness.md (26/11/2026), R1–R7
scope: Moderate — sắp lại backlog Epic 1 và 3, bổ sung hai quyết định kiến trúc
---

# Sprint Change Proposal — vá R1–R7 (Epic 1–3)

## 1. Tóm tắt vấn đề

Readiness gate ngày 26/11/2026 ([implementation-readiness.md](implementation-readiness.md)) kết luận CONCERNS. Bảy mục R1–R7 chạm Epic 1–3, tức sprint đầu:

| # | Loại | Vấn đề |
|---|---|---|
| R1 | Câu hỏi mở | Q1 chưa chốt; `applicationId` Android không đổi được sau lần upload Play đầu tiên, mà Story 1.1 build và ký AAB |
| R2 | Thứ tự | 1.1 cần Firebase `dev` (preview Cloudflare, kiểm Crashlytics web) nhưng project tạo ở 1.2 |
| R3 | Thứ tự | `Result<T, Failure>` + helper UUID ở 3.1, nhưng 1.6 và 2.1 đã dùng |
| R4 | Cỡ story | 1.2 gộp 7 việc; AC cảnh báo mơ hồ (nhắc Remote Config) |
| R5 | Kiến trúc | AD-20 không nói outbox phối hợp với hàng đợi ghi offline của Firestore thế nào → gửi đôi bị AD-12 từ chối thành "bản sửa cũ hơn" giả; chưa có cách phân loại lý do từ chối; chưa có cách biết bản đã nhận bị ghi đè sau |
| R6 | Cỡ story | 3.3 gộp 7 việc |
| R7 | Mâu thuẫn | FR-7 (theo Money Manager): khôi phục Tài khoản tiền không giới hạn; AD-12: mọi `restore` ≤ 30 ngày |

Không có mã nào đã viết; mọi story đang `backlog`. Đây là thời điểm rẻ nhất để vá.

## 2. Phân tích ảnh hưởng

**Checklist:** 1.1–1.3 [x] (trigger là báo cáo readiness, có bằng chứng dòng) · 2.1–2.5 [x] (Epic 1 và 3 vẫn hoàn thành được; không thêm/bỏ epic; không đổi thứ tự epic) · 3.1 [x] PRD: chỉ cập nhật Q1 · 3.2 [!] Spine: AD-7, AD-12, AD-20 · 3.3 [N/A] UX: không đổi màn hay hành vi người dùng thấy · 3.4 [x] CI/Firebase/Play: theo story mới · 4.1 Viable · 4.2 N/A (chưa có gì để rollback) · 4.3 N/A (MVP không đổi).

| Tài liệu | Thay đổi |
|---|---|
| `epics.md` | Story 1.1, 1.2 viết lại; thêm **Story 1.2b**; 3.1 bỏ helper; 3.2 thêm AC replay; 3.3 viết lại; thêm **Story 3.3b**; 3.12 thêm AC phân loại từ chối và ghi đè; 3.16 dẫn ngoại lệ AD-12; inventory (Q1, AD-12, AD-20) |
| `ARCHITECTURE-SPINE.md` | AD-7 (ID mục Lịch sử sửa), AD-12 (`write_id`, replay, ngoại lệ `accounts`), AD-20 (outbox vs hàng đợi Firestore) |
| `prd.md` | Q1: `applicationId` đã chốt; tên hiển thị và tên miền còn mở tới trước Epic 5 |
| `sprint-status.yaml` | Chạy lại generate: thêm `1-2b`, `3-3b`; key của 1.1, 1.2, 3.3, 3.12 đổi theo tiêu đề mới (đều `backlog`, không mất trạng thái) |
| `implementation-readiness.md` | Đánh dấu R1–R7 đã vá |

Dùng hậu tố `b` thay vì đánh số lại để giữ nguyên số của mọi story khác và mọi tham chiếu chéo (script sprint-status hỗ trợ `Story N.Mb`).

## 3. Hướng đi đề xuất

**Direct Adjustment.** Sửa story trong epic hiện có, thêm hai story tách, bổ sung spine. Effort: thấp (chỉ tài liệu). Risk: thấp. Timeline: không đổi số epic; Epic 1 và 3 mỗi epic thêm một story nhưng các story nhỏ hơn.

**Quyết định của Vương (27/11/2026):**
- R1: `applicationId` = `com.ourmoney.app` (flavor `dev` thêm hậu tố `.dev`). Tên hiển thị "OurMoney" và tên miền vẫn là tên tạm, chốt trước Epic 5 (tên hiển thị và manifest PWA đổi được sau).
- R7: theo PRD — khôi phục Tài khoản tiền không giới hạn thời gian; AD-12 thêm ngoại lệ.

## 4. Đề xuất sửa chi tiết

### 4.1 PRD — `prd.md` §12

```
OLD:
- **Q1.** Tên app và tên miền?

NEW:
- **Q1.** Tên app và tên miền? — Một phần đã chốt (27/11/2026): `applicationId` Android = `com.ourmoney.app` (không đổi được sau lần upload Google Play đầu tiên). Tên hiển thị và tên miền vẫn mở, chốt trước Epic 5 (trang xoá tài khoản, chính sách bảo mật).
```

### 4.2 Spine — `ARCHITECTURE-SPINE.md`

**AD-7, mục "bản ghi đi kèm"** (R5):

```
OLD:
    - bản ghi đi kèm: `(primary_id, vai_trò)`.

NEW:
    - bản ghi đi kèm: `(primary_id, vai_trò)`; với mục Lịch sử sửa, `vai_trò` là `history:{write_id}` (AD-12), nên mỗi lần ghi có đúng một mục và máy biết mục đó đã lên máy chủ hay chưa.
```

**AD-12** (R5, R7):

```
OLD:
    - `edited_at` (giờ máy), `updated_by`, `schema_version`;

NEW:
    - `edited_at` (giờ máy), `updated_by`, `schema_version`;
    - `write_id`: UUID v7 của batch, giống nhau trên mọi document trong batch (AD-20);
```

```
OLD:
  - **Bản sửa có `edited_at` muộn hơn thắng** (FR-15). Quy tắc này chỉ áp cho `update`: Rules nhận `update` chỉ khi `edited_at` mới hơn bản đang lưu và không vượt quá `request.time` + 5 phút. Máy lệch đồng hồ quá 5 phút nhận lỗi "Kiểm tra giờ trên máy".

NEW:
  - **Bản sửa có `edited_at` muộn hơn thắng** (FR-15). Quy tắc này chỉ áp cho `update`: Rules nhận `update` chỉ khi `edited_at` mới hơn bản đang lưu và không vượt quá `request.time` + 5 phút. Máy lệch đồng hồ quá 5 phút nhận lỗi "Kiểm tra giờ trên máy".
  - **Gửi lại đúng một lần ghi không bị coi là xung đột:** Rules nhận `update`, `delete`, `restore` khi `write_id` và `edited_at` trùng đúng bản đang lưu (lần gửi lại của chính lần ghi đó, do Firestore tự gửi lại hoặc outbox gửi lại). Nhờ vậy gửi đôi không sinh "bản sửa cũ hơn" giả.
```

```
OLD:
  - App chỉ xoá mềm (`deleted_at`). **Xoá thắng sửa, bất kể `edited_at`:** `delete` luôn được nhận trên document còn sống; document đã xoá chỉ nhận `restore`, trong vòng 30 ngày, do người có quyền sửa nó. Xoá cứng chỉ trong Command.

NEW:
  - App chỉ xoá mềm (`deleted_at`). **Xoá thắng sửa, bất kể `edited_at`:** `delete` luôn được nhận trên document còn sống; document đã xoá chỉ nhận `restore`, trong vòng 30 ngày, do người có quyền sửa nó. Xoá cứng chỉ trong Command.
    - **Ngoại lệ `accounts`** (FR-7, theo Money Manager): Tài khoản tiền đã xoá nhận `restore` **không giới hạn thời gian**, do người có quyền sửa nó (Chủ hộ; chủ Quỹ với Quỹ riêng); không tác vụ dọn nào xoá cứng Tài khoản tiền. Chỉ xoá Hộ hoặc xoá tài khoản (Command) mới xoá cứng.
```

**AD-20** (R5) — thay đoạn outbox:

```
OLD:
  - Mỗi batch được ghi vào **outbox trên máy** (theo Hộ), ngoài cache Firestore, cho tới khi máy chủ xác nhận.
    - Batch bị từ chối được phân loại theo lý do (mất quyền, đã bị xoá, bản sửa cũ hơn, lệch giờ, schema cũ), rồi chuyển sang danh sách "Không đồng bộ được" để người dùng xem lại, sao chép hoặc xuất.
    - Khi rời Hộ, outbox của Hộ đó được đưa cho người dùng xuất hoặc bỏ, không âm thầm xoá.
    - Bản sửa thua hoặc bị từ chối được ghi vào Lịch sử sửa thành `rejected_version`.
  - Outbox cung cấp số thay đổi chờ đồng bộ và tuổi của thay đổi cũ nhất cho giao diện.

NEW:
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
```

### 4.3 Epics — `epics.md`

**Inventory, D. Câu hỏi mở (R1):**

```
OLD:
- Q1 (tên app, tên miền) — ảnh hưởng link xoá tài khoản công khai (FR-31/CR-10), chính sách bảo mật tối thiểu (CR-2) và tên gói trên Google Play ở P1.

NEW:
- Q1 (tên app, tên miền) — `applicationId` đã chốt `com.ourmoney.app` (27/11/2026, Story 1.1). Tên hiển thị và tên miền còn mở, chốt trước Epic 5: ảnh hưởng link xoá tài khoản công khai (FR-31/CR-10), chính sách bảo mật tối thiểu (CR-2), manifest PWA (Story 1.9).
```

**Inventory, LedgerWriter & outbox + giao thức ghi (R5, R7):** chép lại các đoạn mới của AD-7/AD-12/AD-20 ở §4.2 vào phần trích (dòng ~643–665), giữ cùng ý.

**Story 1.1 (R1, R2, R3)** — tiêu đề giữ; sửa AC:

```
OLD (AC 1):
**Then** có app Flutter cho Android và web với cây `lib/app`, … đúng Structural Seed

NEW (AC 1):
**Then** có app Flutter cho Android và web với cây `lib/app`, … đúng Structural Seed
**And** `applicationId` là `com.ourmoney.app` cho flavor `prod` và `com.ourmoney.app.dev` cho flavor `dev`; tên hiển thị tạm "OurMoney" lấy từ resource/ARB để đổi sau không chạm mã (Q1)
```

```
OLD:
**And** đã kiểm tra Crashlytics web SDK qua adapter interop; nếu không dùng được thì ghi quyết định dùng Sentry cho web vào tài liệu dự án (AD-17)

NEW (chuyển sang Story 1.2; ở 1.1 thay bằng):
**Given** `domain/` và `app/`
**When** dựng lõi dùng chung
**Then** có `Result<T, Failure>` (sealed) với đủ loại `Failure` của Conv (cần mạng, không đủ quyền, không tìm thấy, xung đột, bị từ chối khi đồng bộ, dữ liệu không hợp lệ, cần đồng ý lại) và thông điệp lấy từ ARB theo loại; helper UUID v7 cho ID thường và UUID v5 cho các ID xác định của AD-7; có unit test (Conv, AD-7)
```

```
OLD:
**And** job đẩy AAB lên Google Play có sẵn nhưng **tắt** cho tới khi Epic 5 xong; job deploy web lên Cloudflare Workers Static Assets chạy được với preview theo nhánh trỏ vào `dev` (AD-16, AD-18)

NEW:
**And** job đẩy AAB lên Google Play có sẵn nhưng **tắt** cho tới khi Epic 5 xong (AD-16)
```

**Story 1.2 (R2, R4)** — viết lại:

```
### Story 1.2: Hai môi trường Firebase và Emulator

As a nhà phát triển OurMoney,
I want hai môi trường Firebase tách biệt và Emulator Suite cho máy dev lẫn CI,
So that không story nào thử trên dữ liệu thật và bản web xem trước được ngay trên `dev`.

**Acceptance Criteria:**

**Given** chưa có project Firebase
**When** tạo môi trường
**Then** có hai project `dev` và `prod` ở `asia-southeast1`, gói Blaze, cảnh báo ngân sách đặt ngay lúc tạo; Firestore database `(default)`; Functions và Storage cùng vùng (AD-16)
**And** app Android (`com.ourmoney.app`, `com.ourmoney.app.dev`) và web của từng flavor đăng ký và nối đúng project của nó; App Check bật cho Firestore, Functions, Storage (AD-6)

**Given** máy dev hoặc CI
**When** chạy Firebase Emulator Suite (Auth, Firestore, Functions, Storage)
**Then** app flavor `dev` trỏ được vào Emulator bằng một cờ cấu hình, và mọi test tự động chạy trên Emulator (AD-16)

**Given** project `dev` đã có
**When** kiểm Crashlytics web SDK qua adapter interop
**Then** `ErrorReporter` của Story 1.1 có adapter Android (Crashlytics) và web (Crashlytics nếu dùng được, nếu không thì Sentry, ghi quyết định vào tài liệu dự án); vẫn tắt gửi tới khi có đồng ý (AD-17)

**Given** một pull request
**When** GitHub Actions chạy
**Then** job deploy web lên Cloudflare Workers Static Assets tạo preview theo nhánh trỏ vào `dev` (AD-16, AD-18)
```

**Story 1.2b (R4)** — story mới, ngay sau 1.2:

```
### Story 1.2b: Bộ test Security Rules, khuôn Command và cảnh báo

As a nhà phát triển OurMoney,
I want Security Rules mặc định từ chối có test, một khuôn Command chuẩn và cảnh báo khi hệ thống lỗi hoặc vượt chi phí,
So that mọi collection và Command sau này có chỗ đặt, có test, và chủ sản phẩm biết ngay khi có sự cố.

**Acceptance Criteria:**

**Given** `firestore.rules` và `storage.rules` ban đầu
**When** chạy bộ test `test/rules/` bằng `@firebase/rules-unit-testing` trên Emulator
**Then** mặc định từ chối mọi đọc/ghi chưa có rule cho phép, có test chứng minh điều đó, và bộ test chạy trong CI (AD-6)

**Given** thư mục `functions/` (TypeScript, Node 24)
**When** viết một Command mẫu theo khuôn chung
**Then** khuôn kiểm tra đăng nhập, ghi `server_updated_at`, ghi một dòng `audit_log` không chứa số tiền/ghi chú/tên Tài khoản tiền/Danh mục, log có cấu trúc, dùng service account tối thiểu và Secret Manager, không có secret trong mã app (AD-5, AD-15, AD-17)
**And** CI chạy lint và test cho `functions/`, và có job deploy rules + functions theo môi trường

**Given** Cloud Monitoring và Cloud Billing của `prod`
**When** tỉ lệ lỗi Command vượt ngưỡng (log-based metric) hoặc chi phí vượt ngân sách
**Then** có cảnh báo gửi email tới chủ sản phẩm; ngưỡng ghi trong tài liệu dự án (AD-17, NFR-4)
```

**Story 3.1 (R3):**

```
OLD:
**And** có helper UUID v7 cho ID thường và UUID v5 cho bốn trường hợp ID xác định của AD-7, cùng `Result<T, Failure>` với đủ loại `Failure` của Conv

NEW:
**And** entity và use case dùng `Result<T, Failure>` và helper UUID của Story 1.1; không định nghĩa lại (Conv, AD-7)
```

**Story 3.2 (R5)** — thêm vào AC Rules:

```
OLD:
**And** cùng bộ contract test chạy trên adapter `memory/` và trên Firestore Emulator (AD-14)

NEW:
**And** mỗi batch mang `write_id` (UUID v7) trên mọi document; mục Lịch sử sửa có ID UUID v5 `(primary_id, history:{write_id})`; Rules nhận `update`/`delete`/`restore` gửi lại khi `write_id` và `edited_at` trùng bản đang lưu, có test Rules cho gửi đôi (AD-7, AD-12)
**And** cùng bộ contract test chạy trên adapter `memory/` và trên Firestore Emulator (AD-14)
```

**Story 3.3 (R6)** — viết lại, chỉ còn đồng bộ:

```
### Story 3.3: Đồng bộ sổ và kho sổ trên máy

As a Thành viên,
I want sổ trên máy tôi luôn khớp với máy chủ và hiện ngay cả những gì tôi vừa ghi lúc mất mạng,
So that hai người trong nhà nhìn cùng một sổ.

**Acceptance Criteria:**

**Given** listener delta của sổ
**When** đồng bộ
**Then** lọc theo `server_updated_at ≥ mốc`, khử trùng theo `(id, server_updated_at)`, chỉ đẩy mốc từ snapshot `!isFromCache && !hasPendingWrites`, có đối soát định kỳ theo collection; mốc đặt lại về 0 khi cache bị dọn; cache persistent không giới hạn kích thước (AD-21, AD-2)
**And** `LedgerStore` theo Hộ nhận cả bản lạc quan; contract test "ghi offline → hiện ngay ở Sổ" xanh (AD-21)

**Given** tác vụ nền cần dữ liệu sổ
**When** app mở lại
**Then** tác vụ chỉ chạy sau khi listener liên quan có snapshot từ máy chủ, dưới một khoá cho mỗi máy (Web Locks trên web) (AD-21)
```

**Story 3.3b (R5, R6)** — story mới, ngay sau 3.3:

```
### Story 3.3b: Outbox — giữ, xác nhận và chỉ báo chờ đồng bộ

As a Thành viên được ghi,
I want thay đổi tôi ghi lúc mất mạng được giữ an toàn trên máy và tự đồng bộ khi có mạng,
So that không Giao dịch nào mất, kể cả khi app bị tắt trước lúc đồng bộ.

**Acceptance Criteria:**

**Given** một batch từ `LedgerWriter`
**When** ghi
**Then** batch kèm `write_id` vào outbox trên máy (theo Hộ, ngoài cache Firestore); tắt app rồi mở lại vẫn còn (NFR-1, AD-20)
**And** Firestore SDK là bên gửi và gửi lại; outbox chỉ gửi lại khi cache đã bị dọn hoặc web không có persistence, với nguyên ID, `write_id`, `edited_at` (AD-20)

**Given** batch đang chờ
**When** `commit()` thành công, hoặc sau khi mở lại app SDK hết ghi chờ và listener có snapshot từ máy chủ mang dấu của batch (document tồn tại / có `deleted_at` / có mục Lịch sử sửa `history:{write_id}` / mang đúng `write_id`)
**Then** batch được xác nhận và rời hàng chờ; outbox giữ biên nhận 30 ngày; không có dấu thì batch được đánh dấu bị từ chối, không gửi lại, không âm thầm bỏ (AD-20)
**And** contract test: tắt app giữa chừng rồi mở lại không sinh lần ghi trùng và không sinh "bản sửa cũ hơn" giả

**Given** outbox có N thay đổi chờ
**When** xem Home hoặc sidebar
**Then** Home có dòng "N Giao dịch chờ đồng bộ" đầu nội dung (không chạm được), sidebar "N thay đổi chờ đồng bộ", ẩn khi N = 0, không có câu "đã cập nhật tất cả"; cổng đếm của Epic 1/2 giờ đọc từ outbox (UX-DR253, UX-DR384)
**And** đăng xuất khi N > 0 hiện S36 với đúng số N, chỉ cho "Đồng bộ rồi đăng xuất" hoặc "Huỷ"; offline thì lựa chọn đầu chờ tới khi có mạng (FR-1, UX-DR280)

**Given** rời Hộ hoặc bị xoá khỏi Hộ khi outbox của Hộ đó còn thay đổi
**When** xử lý
**Then** người dùng được xem và chọn bỏ; không âm thầm xoá ("Xuất ra file" thêm ở Epic 5) (AD-15, UX-DR270)

**Given** Safari iPhone và thay đổi chờ cũ nhất ≥ 24 giờ
**When** mở app
**Then** dòng chờ đồng bộ thành `offline-banner` biến thể cảnh báo ở mọi màn: "N Giao dịch chưa đồng bộ hơn 1 ngày. Mở OurMoney khi có mạng để đồng bộ." (AD-18, UX-DR390)
```

**Story 3.12 (R5, R6)** — đổi tiêu đề và thêm AC (giữ nguyên các AC cũ):

```
OLD:
### Story 3.12: Lịch sử sửa và xung đột khi cùng sửa offline

NEW:
### Story 3.12: Lịch sử sửa, xung đột và thay đổi bị từ chối
```

Thêm vào cuối story:

```
**Given** outbox có batch bị từ chối (Story 3.3b)
**When** phân loại
**Then** lý do lấy theo thứ tự của AD-20 từ trạng thái máy chủ: mất quyền, schema cũ, đã bị xoá, lệch giờ, bản sửa cũ hơn, không rõ lý do; batch vào danh sách "Không đồng bộ được" để xem lại hoặc sao chép; Home hiện "N thay đổi cần xem lại" (AD-20, UX-DR255)
**And** có test cho từng lý do trên Emulator

**Given** bản sửa của tôi đã được nhận rồi bị bản sửa của người khác ghi đè, mà bản kia được sửa trước lúc bản của tôi lên máy chủ
**When** listener nhận bản kia
**Then** tôi thấy cùng thông báo bản thua như trên; bản của tôi vẫn xem được trong Lịch sử sửa (AD-20, UX-DR255)
```

**Story 3.16 (R7):**

```
OLD:
**Then** tài khoản và Thu/Chi của nó trở lại; khôi phục không giới hạn thời gian (FR-7, UX-DR167)

NEW:
**Then** tài khoản và Thu/Chi của nó trở lại; khôi phục không giới hạn thời gian; Rules cho `accounts` nhận `restore` không giới hạn thời gian (ngoại lệ AD-12), có test Rules (FR-7, AD-12, UX-DR167)
```

### 4.4 UX

Không đổi. Câu chữ "N thay đổi cần xem lại" và "Không đồng bộ được" giữ như hiện tại (lệch tên giữa spine và UX là R30, vá sau).

## 5. Bàn giao

- **Phạm vi:** Moderate (sắp lại backlog, bổ sung spine).
- **Người thực hiện:** Developer agent (phiên này) áp các sửa ở §4 vào `prd.md`, `ARCHITECTURE-SPINE.md`, `epics.md`; chạy lại `bmad-sprint-planning` để cập nhật `sprint-status.yaml`; đánh dấu R1–R7 trong `implementation-readiness.md`.
- **Vương:** chốt tên hiển thị và tên miền trước Epic 5.
- **Tiêu chí xong:**
  - `sprint-status.yaml` có `1-2b-…` và `3-3b-…`, tổng 89 story, mọi trạng thái `backlog`, không có cảnh báo heading mới;
  - spine AD-12/AD-20 có `write_id`, quy tắc gửi lại, xác nhận, phân loại, ngoại lệ `accounts`;
  - không còn AC nào ở Epic 1 dựa vào story sau nó (trừ tham chiếu "Story 1.6" về đồng ý báo lỗi, vốn là điều kiện bật, không phải phụ thuộc build).
