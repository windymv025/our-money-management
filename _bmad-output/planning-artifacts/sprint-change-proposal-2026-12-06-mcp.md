# Sprint Change Proposal — Kết nối AI bên ngoài qua MCP

- **Ngày:** 06/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt (Vuong, 06/12/2026); Epic 14 chạy cuối P1, sau Epic 13; đã áp dụng vào PRD, spine, EXPERIENCE.md, DESIGN.md, epics.md
- **Phân loại:** Moderate (thêm FR-58…FR-60, AD-26, Epic 14 với 5 story; sửa nhỏ AD-5, AD-6, AD-8, EXPERIENCE; không đổi phạm vi các epic khác)

## 1. Tóm tắt vấn đề

**Nguồn:** yêu cầu mới của chủ sản phẩm (06/12/2026): kết nối OurMoney với AI bên ngoài như Claude để AI đọc sổ và thêm, sửa, xoá nội dung. Không phải lỗi kỹ thuật.

**Quyết định đã chốt trong trao đổi:**
- Giao thức: **MCP** (Model Context Protocol), máy chủ từ xa kiểu Streamable HTTP.
- Nền tảng: **Firebase Cloud Functions** (TypeScript, `asia-southeast1`), không dùng Cloudflare Workers. Lý do: dùng lại Admin SDK, mẫu `defineCommand`, `audit_log`, Secret Manager và cách test trên Emulator; không đưa khoá service account ra ngoài Google.
- **AI không ghi thẳng vào sổ.** Mọi thêm, sửa, xoá từ AI là **đề xuất**; Thành viên xác nhận trong app, app ghi qua `LedgerWriter` như mọi lần ghi khác. Giữ nguyên nguyên tắc PRD §4.13 và §8 ("không có gì vào sổ khi Người dùng chưa xác nhận") và quy tắc spine "mọi lần ghi sổ đi qua `LedgerWriter`".
- Xác thực: giai đoạn 1 là **token cá nhân** theo từng lần làm Thành viên (dùng với Claude Code, Claude Desktop); giai đoạn 2 là **OAuth 2.1** để thêm làm connector trên claude.ai (web, điện thoại).
- Chi phí AI do người dùng tự trả qua gói AI của họ; không tính Lượt AI (FR-40), không dùng proxy Trợ lý AI của P3.

**Bằng chứng / bối cảnh trong tài liệu:**
- PRD §4.13 (Trợ lý AI, P3) đã có mô hình "Giao dịch đề xuất + xác nhận" (FR-39) nhưng là trợ lý trong app, gắn Lượt AI và Gói. MCP là đường khác: AI của người dùng, ngoài app.
- Spine AD-5 chỉ cho Command dạng callable hoặc scheduled; AD-6 bật App Check cho Functions. Một endpoint MCP cho client ngoài không có App Check token, nên cần quy định riêng.
- Đây là tính năng **chỉ có ở OurMoney**; Money Manager không có, không áp parity.

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story kích hoạt | [x] | Không có; yêu cầu mới của chủ sản phẩm |
| 1.2 Vấn đề cốt lõi | [x] | Tính năng mới: AI bên ngoài đọc sổ và đề xuất thay đổi |
| 1.3 Bằng chứng | [x] | Xem §1 |
| 2.1 Epic hiện tại (6) | [x] | Không đổi phạm vi Epic 6 |
| 2.2 Thay đổi cấp epic | [x] | Thêm Epic 14 |
| 2.3 Epic tương lai | [!] | Epic 7–13 thêm loại Tài khoản tiền, định kỳ, Trả góp…: công cụ MCP phải theo kịp (quy tắc chung ở §2 "Epic") |
| 2.4 Epic mới | [x] | Epic 14 "Kết nối AI bên ngoài qua MCP" |
| 2.5 Thứ tự epic | [x] | Cuối P1, sau Epic 13 (Vuong chốt 06/12/2026) |
| 3.1 PRD | [!] | Mục mới §4.16, FR-58…FR-60; §7, §8, §9.1, §12, §13 |
| 3.2 Kiến trúc | [!] | AD-26 mới; AD-5, AD-6, AD-8 sửa nhỏ; §Stack, cây Firestore, Structural Seed, Capability map |
| 3.3 UX | [!] | EXPERIENCE: S41, S42, S43, dòng S34, bảng Quỹ riêng; DESIGN: `proposal-card`, `token-reveal` |
| 3.4 Tài liệu khác | [!] | `docs/mcp.md` (cách kết nối) do story viết; chính sách bảo mật (CR-2) thêm đoạn MCP |
| 4.1 Điều chỉnh trực tiếp | [x] | Khả thi, chọn |
| 4.2 Rollback | [N/A] | Không có gì cần hoàn tác |
| 4.3 Xem lại MVP | [x] | P1 thêm FR-58…FR-60; không bỏ gì |

### Epic

- **Epic 14 (mới):** 5 story, xem §4.5. Dựa vào Epic 2 (Vai trò, vòng đời Thành viên), Epic 3 (`LedgerWriter`, hình dạng Giao dịch), Epic 5 (Command xoá tài khoản, xoá Hộ), Epic 6 (Quỹ riêng, bí danh `pf:`).
- **Epic 6** (đang chạy trên `auto/epic-6`): không đổi; không sửa phần Epic 6 trong `epics.md`.
- **Epic 7–13:** quy tắc chung mới: story nào thêm loại Tài khoản tiền, trường Giao dịch hay loại bản ghi mới mà Epic 14 đã xong thì cập nhật luôn ánh xạ của công cụ MCP và test của nó. Nếu Epic 14 chạy sau Epic 13 thì quy tắc này không phát sinh việc.
- **P3 Trợ lý AI (FR-37…FR-42):** dùng lại `proposal-card` và cách xác nhận của S42; đề xuất từ MCP và từ Trợ lý AI cùng một mô hình dữ liệu khi đó.

### Tài liệu

- **PRD:** §4.16 mới (FR-58 kết nối và quyền, FR-59 công cụ đọc, FR-60 đề xuất thay đổi và xác nhận); §7 thêm dữ liệu đi tới AI do người dùng chọn; §8 làm rõ non-goal; §9.1 thêm FR-58…FR-60 vào P1; §12 câu hỏi mở Q mới; §13 giả định.
- **Spine:** AD-26 mới; AD-5 thêm 2 Command và ngoại lệ HTTP; AD-6 thêm document chỉ máy chủ ghi và ngoại lệ App Check; AD-8 `origin` thêm `ai`; §Stack thêm `@modelcontextprotocol/sdk` 1.32.2 và `zod`; cây Firestore; Structural Seed `functions/src/mcp/`; Capability map.
- **EXPERIENCE.md:** S41 Kết nối AI, S42 Đề xuất từ AI, S43 Trang cho phép kết nối (OAuth); S34 thêm nhóm "Kết nối AI"; bảng "Quyền riêng tư Quỹ riêng trên mọi bề mặt" thêm dòng MCP.
- **DESIGN.md:** component `proposal-card`, `token-reveal`, `proposal-banner`.
- **epics.md:** Epic 14 trong Epic List và phần chi tiết; FR-58…FR-60 vào Requirements Inventory và FR Coverage Map; UX-DR409…UX-DR413.
- **sprint-status.yaml:** thêm `epic-14`, 5 story, `epic-14-retrospective` (qua `bmad-sprint-planning`).

### Kỹ thuật

- `functions/`: thêm `@modelcontextprotocol/sdk` 1.32.2 (kéo theo `express`, `zod`); HTTP function `mcp` (onRequest v2), không giữ phiên: mỗi request tạo `McpServer` + `StreamableHTTPServerTransport` mới, trả JSON (không cần SSE).
- Firestore: `mcp_tokens/{token_id}` (gốc, chỉ máy chủ), `households/{hid}/private/{membership_id}/proposals/{id}` (vùng riêng của người tạo đề xuất), `households/{hid}/settings/integrations` (Chủ hộ ghi), `config/app.mcp_enabled` (FR-36); giai đoạn 2 thêm `mcp_oauth_clients`, `mcp_oauth_requests`, `mcp_oauth_codes`, `mcp_oauth_grants` (chỉ máy chủ).
- Rules: token và OAuth không cho app đọc/ghi; đề xuất chỉ chủ vùng riêng đọc và chỉ được đổi trạng thái; `origin` nhận thêm `ai`.
- Command có sẵn `removeMember`, `leaveHousehold`, `transferOwnership` (không đổi), `deleteAccount`, `deleteHousehold`: thu hồi token và grant OAuth của người/Hộ liên quan.
- Secret Manager: `MCP_TOKEN_PEPPER` (HMAC băm token cá nhân và token OAuth; không cần khoá ký).
- App: S41, S42, banner trên Home; use case xác nhận đề xuất đi qua `LedgerWriter`.
- Chi phí vận hành: trong hạn mức miễn phí của Cloud Functions và Firestore với quy mô gia đình; không có chi phí model.

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp (Direct Adjustment):** thêm FR, AD và Epic 14; không rollback, không bỏ phạm vi nào.

- **Lý do:** tính năng độc lập, đứng trên các lớp đã có (Command, `LedgerWriter`, Quỹ riêng). Mô hình đề xuất + xác nhận giữ mọi bất biến của sổ ở một chỗ (Dart) và chặn được prompt injection: AI không tự xoá hay sửa được gì.
- **Công sức:** vừa–lớn. Phần tốn nhất: 14.2 (máy chủ, xác thực, quyền đọc, Quỹ riêng) và 14.5 (OAuth).
- **Rủi ro:**
  - Bảo mật: endpoint công khai không có App Check; bù bằng token mạnh (256 bit, băm HMAC, hết hạn, thu hồi), kiểm Thành viên ở mỗi request, giới hạn tần suất, test quyền đầy đủ.
  - Riêng tư: lộ Quỹ riêng người khác qua công cụ đọc; chặn bằng cùng quy tắc với app và test riêng.
  - Dữ liệu sổ đi tới nhà cung cấp AI do người dùng chọn: cần đồng ý riêng (như CR-9) và nói rõ trong chính sách bảo mật.
  - Lệch dữ liệu: công cụ đọc viết bằng TypeScript phải hiểu đúng hình dạng Giao dịch (AD-8); không tính Số dư hay tổng ở máy chủ (AD-11), AI tự cộng từ danh sách.
  - Phụ thuộc bên ngoài: connector claude.ai và gói Claude hỗ trợ nó có thể đổi; giai đoạn 2 cắt được mà không ảnh hưởng 14.1–14.4.
- **Thứ tự (cần Vuong chốt):**
  - **Mặc định:** Epic 14 chạy cuối P1, sau Epic 13 `[ASSUMPTION]`. Dữ liệu sổ đã đủ hình dạng, không phải sửa công cụ MCP theo từng epic sau.
  - **Phương án kéo sớm:** chạy ngay sau Epic 6 và Stories 4.8, 4.9. Có MCP sớm, đổi lại các story Epic 7–13 phải cập nhật ánh xạ MCP (quy tắc ở §2).
- **Ảnh hưởng tiến độ:** thêm một epic vào P1; không đổi mốc của epic khác.

## 4. Đề xuất sửa chi tiết

### 4.1 PRD — prds/prd-our-money-management-2026-11-24/prd.md

```
Section: sau §4.15 (trước "## 5. Mô hình kiếm tiền"), mục mới

NEW:
### 4.16 Kết nối AI bên ngoài (MCP)

**Mô tả:** Thành viên nối OurMoney với AI của chính mình (ví dụ Claude) qua MCP (Model Context Protocol). AI đọc được sổ trong đúng phạm vi người đó được xem, và đề xuất thêm, sửa, xoá Giao dịch. **Không có gì vào sổ khi Thành viên chưa xác nhận trong app.** AI chạy bằng gói AI của người dùng, nên không tính Lượt AI (FR-40) và không phụ thuộc Gói của Hộ. Tính năng chỉ có ở OurMoney, không theo Money Manager. Quyết định của chủ sản phẩm, 06/12/2026.

#### FR-58: Kết nối và quyền truy cập
Thành viên tạo được kết nối cho AI của mình và thu hồi bất cứ lúc nào.
- Giai đoạn 1: **mã kết nối** (token) tạo trong app (S41), hiện **một lần**, có tên do người dùng đặt và hạn dùng (mặc định 90 ngày, tối đa 365). Tối đa 5 mã còn hiệu lực mỗi Thành viên mỗi Hộ. `[ASSUMPTION]`
- Giai đoạn 2: kết nối từ claude.ai (web, điện thoại) bằng cách đăng nhập OurMoney và bấm Cho phép (OAuth); kết nối này hiện cùng danh sách ở S41 và thu hồi được.
- Một kết nối thuộc về **một lần làm Thành viên** của một Hộ: chỉ thấy và đề xuất trong đúng phạm vi người đó có trong app (FR-5, FR-13). Người xem chỉ đọc; Người ghi tạm khoá chỉ đọc. `[ASSUMPTION]`
- Kết nối mất hiệu lực ngay khi Thành viên rời Hộ, bị xoá, xoá tài khoản, hoặc Hộ bị xoá.
- Chủ hộ bật/tắt MCP cho cả Hộ (mặc định **tắt**); chủ sản phẩm tắt được toàn hệ thống từ xa (FR-36). `[ASSUMPTION: mặc định tắt]`
- Lần đầu tạo kết nối, Thành viên được giải thích dữ liệu sổ sẽ đi tới nhà cung cấp AI mà họ chọn, ngoài kiểm soát của OurMoney, và phải đồng ý riêng (như CR-9).
- S41 hiện mỗi kết nối: tên, ngày tạo, lần dùng gần nhất, hạn dùng, ứng dụng AI (tên client tự khai).

#### FR-59: AI đọc sổ
Qua kết nối, AI đọc được: danh sách Tài khoản tiền (kể cả Quỹ chung và Quỹ riêng của chính người đó), Danh mục, và Giao dịch trong một khoảng ngày.
- Phạm vi giống hệt những gì Thành viên đó thấy trong app; Quỹ riêng của người khác chỉ hiện "Quỹ riêng của <tên Thành viên>" ở phía Chuyển khoản, không có tên Quỹ, Số dư, hay Thu/Chi bên trong (FR-13).
- Không trả Số dư hay tổng đã tính sẵn; AI tự cộng từ Giao dịch. `[ASSUMPTION: bản đầu]`
- Không trả Giao dịch đã xoá, Lịch sử sửa, ảnh hoá đơn.
- Khoảng ngày tối đa 366 ngày mỗi lần đọc, có phân trang. `[ASSUMPTION]`

#### FR-60: AI đề xuất thay đổi, Thành viên xác nhận
AI tạo được đề xuất: thêm Giao dịch (Thu, Chi, Chuyển khoản), sửa một Giao dịch, xoá một Giao dịch.
- Đề xuất nằm trong hộp "Đề xuất từ AI" (S42) của **chính Thành viên sở hữu kết nối**, không ai khác thấy. Home hiện số đề xuất đang chờ.
- Mỗi đề xuất là một thẻ đủ trường, sửa được trên thẻ, với Xác nhận hoặc Bỏ (như FR-39). Xác nhận thì app ghi như Thành viên tự ghi: cùng quyền, cùng Lịch sử sửa, đồng bộ tới Hộ.
- Giao dịch thêm qua đề xuất mang nguồn "AI" và ghi người xác nhận; sửa và xoá qua đề xuất ghi nguồn "AI" trong Lịch sử sửa.
- AI chỉ dùng Tài khoản tiền và Danh mục có sẵn mà Thành viên được dùng; không tạo Tài khoản tiền, Danh mục, Quỹ mới. Đề xuất sửa/xoá chỉ cho Giao dịch Thành viên đó được sửa/xoá trong app.
- Giao dịch bị đổi sau khi AI đề xuất sửa/xoá: thẻ báo "Giao dịch đã đổi sau khi AI đề xuất" và hiện bản hiện tại để Thành viên xem lại trước khi xác nhận.
- Bản đầu không đề xuất: phí Chuyển khoản, Chuyển khoản khác tiền tệ, Trả góp, Giao dịch định kỳ, Tách Giao dịch, ảnh, điều chỉnh số dư, sửa hàng loạt. `[ASSUMPTION]`
- Đề xuất chưa xử lý tự huỷ sau 7 ngày. `[ASSUMPTION]`
- Giới hạn: tối đa 100 đề xuất đang chờ mỗi Thành viên. `[ASSUMPTION]`

#### NFR riêng của MCP
- Công cụ đọc trả kết quả trong ≤ 3 giây ở 90% trường hợp với một năm dữ liệu của Hộ gia đình, không tính lần khởi động lạnh. `[ASSUMPTION]`
- Log, analytics, `audit_log` của MCP không chứa số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ (NFR chung).
- Giới hạn tần suất mỗi kết nối (mặc định 60 lần gọi mỗi phút), chỉnh từ xa được (FR-36). `[ASSUMPTION]`
```

```
Section: §7 Quyền riêng tư và pháp lý — thêm gạch đầu dòng

NEW:
- Kết nối AI bên ngoài (FR-58): dữ liệu sổ trong phạm vi của Thành viên đi tới nhà cung cấp AI do chính người đó chọn và chịu điều khoản của nhà cung cấp đó. OurMoney yêu cầu đồng ý riêng trước khi tạo kết nối, chính sách bảo mật (CR-2) có đoạn riêng về MCP, và Thành viên thu hồi kết nối bất cứ lúc nào.
```

```
Section: §8 Ngoài mục tiêu — gạch đầu dòng về Trợ lý AI

OLD:
- Trợ lý AI không tự ghi vào sổ khi chưa có xác nhận, không tư vấn tài chính hay đầu tư, không trả lời ngoài chủ đề ghi Giao dịch (§4.13).
NEW:
- Trợ lý AI không tự ghi vào sổ khi chưa có xác nhận, không tư vấn tài chính hay đầu tư, không trả lời ngoài chủ đề ghi Giao dịch (§4.13). AI bên ngoài nối qua MCP (§4.16) cũng không ghi được vào sổ khi chưa có xác nhận; OurMoney không kiểm soát câu trả lời của AI đó.
```

```
Section: §9.1 P1 — dòng **Tính năng:**

OLD: … FR-50…FR-57; CR-1, CR-2 (bản tối thiểu), CR-3, CR-10.
NEW: … FR-50…FR-57, FR-58…FR-60 (kết nối AI qua MCP; giai đoạn 2 OAuth cắt được nếu cần — quyết định của chủ sản phẩm, 06/12/2026); CR-1, CR-2 (bản tối thiểu), CR-3, CR-10.
```

```
Section: §12 Câu hỏi mở — thêm

NEW:
- Q-MCP-1: Từ P3, MCP có gắn với Gói trả phí không (ví dụ chỉ Premium)? Bản P1 không giới hạn theo Gói.
- Q-MCP-2: Bản đầu có cần công cụ đọc Số dư/tổng theo Kỳ tính ở máy chủ không? Hiện không (AD-11, AD-26).
```

```
Section: §13 Danh sách giả định — thêm các giả định đánh dấu [ASSUMPTION] ở FR-58…FR-60.
```

Lý do: tính năng mới cần FR có thể kiểm, giữ nguyên tắc xác nhận trước khi lưu và quy tắc Quỹ riêng; ghi rõ không theo Money Manager.

### 4.2 Kiến trúc — ARCHITECTURE-SPINE.md

```
Section: ## Invariants & Rules — AD mới sau AD-25

NEW:
### AD-26 — Máy chủ MCP cho AI bên ngoài

- **Binds:** FR-58, FR-59, FR-60
- **Prevents:** AI ghi thẳng vào sổ, vượt `LedgerWriter`; lộ Quỹ riêng người khác qua công cụ đọc; token lộ là lộ cả Hộ mãi mãi; kết nối còn sống sau khi người dùng rời Hộ; nghiệp vụ sổ bị viết lại bằng TypeScript.
- **Rule:**
  - Endpoint: HTTP function `mcp` (Cloud Functions v2, `asia-southeast1`), MCP Streamable HTTP **không giữ phiên**: mỗi request tạo `McpServer` + transport mới, trả JSON. Thư viện `@modelcontextprotocol/sdk` (§Stack).
  - Function này **không** bật App Check (client ngoài không có token App Check); mọi kiểm quyền nằm trong code của nó và có test trên Emulator. Không CORS cho trình duyệt.
  - **Xác thực giai đoạn 1:** `Authorization: Bearer om_pat_<256 bit ngẫu nhiên, base64url>`. Lưu ở `mcp_tokens/{token_id}` (chỉ máy chủ): HMAC-SHA256 của token với `MCP_TOKEN_PEPPER` (Secret Manager), `uid`, `hid`, `membership_id`, `label`, `client_name`, `created_at`, `expires_at`, `last_used_at`, `revoked_at`. So sánh thời gian hằng. Token chỉ hiện một lần; không bao giờ nằm trong URL, log hay `audit_log`.
  - **Xác thực giai đoạn 2:** OAuth 2.1 theo đặc tả MCP bằng `mcpAuthRouter` của SDK (metadata RFC 8414 và RFC 9728, đăng ký client tự động RFC 7591, `/authorize`, `/token`, `/revoke`, PKCE S256 bắt buộc) với một `OAuthServerProvider` tự viết lưu ở Firestore: `mcp_oauth_clients`, `mcp_oauth_requests` (yêu cầu cho phép đang chờ, 10 phút), `mcp_oauth_codes` (băm, 10 phút, dùng một lần), `mcp_oauth_grants` (chỉ máy chủ). `/authorize` chuyển trình duyệt sang S43 (route của bản web) với ID yêu cầu; người dùng đăng nhập Firebase Auth, chọn Hộ, bấm Cho phép → Command `approveMcpAuthorization` (callable, App Check như thường) tạo code và trả URL chuyển về `redirect_uri` đã đăng ký (khớp chính xác). Access token và refresh token là chuỗi ngẫu nhiên **mờ** (không JWT, không khoá ký), lưu dạng HMAC như token cá nhân: access 1 giờ, refresh 30 ngày, xoay vòng mỗi lần dùng; refresh token cũ bị dùng lại → thu hồi cả grant. Scope `ledger:read`, `ledger:propose`. Một grant gắn với một lần làm Thành viên như token; mỗi request đi qua cùng phần kiểm Thành viên. Endpoint dùng URL `*.run.app` của function gen2 (function giữ cả origin, nên đặt được `/.well-known/…` ở gốc) `[ASSUMPTION: kiểm ở Story 14.5]`.
  - **Mỗi request** kiểm lại từ đầu: token/grant còn hạn, chưa thu hồi; `members/{uid}` của Hộ còn `active` và đúng `membership_id`; Hộ chưa xoá; `users/{uid}` không có xác ghi xoá; `settings/integrations.mcp_enabled` của Hộ và `config/app.mcp_enabled` đang bật. Vai trò đọc lại mỗi lần, không lưu trong token.
  - **Công cụ:** `list_accounts`, `list_categories`, `list_transactions(from, to, cursor, filter)`, `propose_transaction`, `propose_edit`, `propose_delete`. Người xem và Người ghi tạm khoá chỉ có ba công cụ đầu.
  - **Đọc** bằng Admin SDK: sổ chung của Hộ và **chỉ** vùng riêng `private/{membership_id}` của chính kết nối. Phía Chuyển khoản mang bí danh `pf:` của người khác trả về nhãn "Quỹ riêng của <tên Thành viên>" (AD-4), không bao giờ đọc vùng riêng người khác. Bỏ bản ghi có `deleted_at`, mục Lịch sử sửa, bản ghi hệ thống. Không tính Số dư hay tổng (AD-11). Tiền trả dạng số nguyên đơn vị nhỏ + mã ISO 4217 (AD-10); ngày theo `occurred_on` (AD-9).
  - **Ghi:** công cụ `propose_*` **chỉ** tạo document đề xuất ở `households/{hid}/private/{membership_id}/proposals/{id}` (ID UUID v7, AD-7): `action` (`create|edit|delete`), `target_id`, `base_edited_at`, `payload` (tập con hình dạng AD-8), `client_name`, `token_id`, `created_at`, `expires_at`, `status` (`pending|confirmed|dismissed|expired`), `resolved_at`. Máy chủ kiểm trước khi tạo: ID tham chiếu tồn tại và Thành viên được dùng, số tiền là số nguyên khác 0, tiền tệ của Tài khoản tiền, Danh mục đúng loại Thu/Chi, Chuyển khoản không có Danh mục, Giao dịch đích sửa/xoá được theo FR-5/FR-13. Máy chủ **không bao giờ** ghi vào `transactions` hay vùng riêng ngoài `proposals`.
  - **Áp dụng:** chỉ app, qua use case xác nhận → `LedgerWriter` (AD-20), đúng quyền của người xác nhận. Thêm mới mang `origin: ai` (AD-8) và `proposal_id`; sửa/xoá ghi `via: ai` vào mục Lịch sử sửa. `base_edited_at` khác `edited_at` hiện tại → app bắt xem lại trước khi xác nhận. App chỉ được đổi `status`, `resolved_at` của đề xuất (Rules).
  - **Thu hồi:** Command `revokeMcpToken`; `removeMember`, `leaveHousehold`, `deleteAccount`, `deleteHousehold` đặt `revoked_at` cho mọi token và grant liên quan trong cùng job. Đề xuất hết hạn dọn bằng job theo lịch.
  - **Giới hạn:** tần suất theo token (mặc định 60 lần gọi/phút, đếm ở Firestore); tối đa 5 token còn hiệu lực mỗi lần làm Thành viên; tối đa 100 đề xuất `pending`; `list_transactions` tối đa 366 ngày và 500 dòng mỗi trang. Giá trị chỉnh ở `config/app` (FR-36).
  - **Quan sát:** mỗi lần gọi một log có cấu trúc (`token_id`, công cụ, số dòng, kết quả, thời gian); tạo/thu hồi token và mỗi đề xuất ghi một dòng `audit_log` (AD-5). Không số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ.
  - **Test:** chỉ trên Emulator: test handler qua client của SDK trên HTTP, test Rules cho `mcp_tokens`, `proposals`, `settings/integrations`, test riêng cho Quỹ riêng người khác và cho Thành viên đã rời.
```

```
Section: AD-5 — danh sách P1 và quy tắc

NEW (thêm vào danh sách P1):
    - `createMcpToken`, `revokeMcpToken`, `approveMcpAuthorization` (AD-26);
NEW (thêm gạch đầu dòng):
  - Ngoại lệ: endpoint MCP là HTTP function, không phải callable; nó không ghi sổ, chỉ ghi đề xuất, token, trạng thái OAuth (AD-26).
```

```
Section: AD-6 — Các document chỉ máy chủ ghi

NEW (thêm):
    - `mcp_tokens`, `mcp_oauth_clients`, `mcp_oauth_requests`, `mcp_oauth_codes`, `mcp_oauth_grants`; tạo đề xuất trong `private/{membership_id}/proposals` (chủ vùng riêng chỉ đổi `status`, `resolved_at`).
NEW (sửa dòng App Check):
  - Bật App Check cho Firestore, Functions, Storage, trừ HTTP function `mcp` (AD-26). Mỗi rule có test trên Emulator, chạy trong CI.
NEW: `settings/integrations` (Chủ hộ ghi) cạnh `settings/{period|display|currency}`.
```

```
Section: AD-8 — dòng origin

OLD: - Điều chỉnh, phí, định kỳ, sao chép, nhập, AI là trường `origin` hoặc liên kết, không phải `kind`.
NEW: - Điều chỉnh, phí, định kỳ, sao chép, nhập, AI là trường `origin` hoặc liên kết, không phải `kind`. Giá trị `origin`: `normal`, `adjustment`, `fee`, `recurring`, `copy`, `import`, `ai` (Giao dịch thêm từ đề xuất của AI, AD-26; dùng chung cho Trợ lý AI P3).
```

```
Section: ## Stack — thêm dòng

NEW:
| @modelcontextprotocol/sdk / zod (functions, thêm 06/12/2026: máy chủ MCP, AD-26) | 1.32.2 / theo peer của SDK (^3.25 hoặc ^4) |
```

```
Section: cây Firestore — thêm

NEW:
mcp_tokens/{token_id}                        Token MCP (chỉ máy chủ; AD-26)
mcp_oauth_clients|requests|codes|grants/{id}  Trạng thái OAuth của MCP (chỉ máy chủ; giai đoạn 2)
households/{hid}/settings/integrations       mcp_enabled (Chủ hộ ghi)
households/{hid}/private/{membership_id}/proposals/{id}   Đề xuất từ AI (máy chủ tạo; chủ vùng đổi trạng thái)
```

```
Section: Structural Seed — functions/src

NEW: functions/src/mcp/ (server.ts: dựng McpServer và công cụ; auth.ts: token và OAuth; read.ts: đọc theo quyền; propose.ts: kiểm và tạo đề xuất; index.ts: export `mcp`)
App: lib/domain/proposals/ (use case xác nhận, bỏ), lib/data/firestore/proposals/, lib/presentation/proposals/ (S42), lib/presentation/settings/mcp/ (S41)
```

```
Section: Capability → Architecture Map — thêm dòng

NEW:
| Kết nối AI qua MCP (FR-58..FR-60, P1) | HTTP function `mcp` + Command token + use case xác nhận qua LedgerWriter | AD-5, AD-6, AD-20, AD-26 |
```

Lý do: một AD duy nhất buộc mọi phần (endpoint, xác thực, đọc, đề xuất, thu hồi, giới hạn, test) để các story không tự quyết khác nhau; nêu rõ ngoại lệ App Check và Command.

### 4.3 UX — EXPERIENCE.md

```
Section: Danh mục bề mặt — thêm 3 dòng sau S40

NEW:
| S41 | Kết nối AI (MCP): bật/tắt cho Hộ (Chủ hộ), danh sách kết nối, tạo mã kết nối (hiện một lần + cách dán vào Claude), thu hồi | Cài đặt › Kết nối AI | Settings › AI connections | FR-58 | §Kết nối AI |
| S42 | Đề xuất từ AI: danh sách thẻ đề xuất, sửa trên thẻ, Xác nhận / Bỏ, Xác nhận tất cả | banner trên Home; Cài đặt › Kết nối AI | như mobile, mở thành panel bên phải | FR-60 | §Kết nối AI |
| S43 | Trang cho phép kết nối (OAuth): tên ứng dụng AI, Hộ, quyền (đọc, đề xuất), Cho phép / Từ chối | mở từ claude.ai, chạy trên bản web | như mobile | FR-58 | §Kết nối AI |
```

```
Section: Nội dung S34 Cài đặt — thêm nhóm sau "Dữ liệu"

NEW: · **Kết nối AI** (S41, FR-58)
```

```
Section: mục mới "## Kết nối AI" (sau "## Quyền riêng tư Quỹ riêng trên mọi bề mặt")

NEW:
## Kết nối AI

- **Bật cho Hộ:** S41 của Chủ hộ có công tắc "Cho phép kết nối AI trong Hộ" (mặc định tắt). Người khác thấy trạng thái, không đổi được. Tắt → mọi kết nối của Hộ ngừng ngay, đề xuất đang chờ vẫn còn để xử lý.
- **Tạo mã:** "Tạo mã kết nối" → đồng ý riêng (lần đầu) → đặt tên ("Claude trên laptop") và hạn dùng (30/90/365 ngày) → `token-reveal`: mã hiện một lần, nút Sao chép, hai đoạn hướng dẫn (Claude Code, Claude Desktop) có sẵn URL máy chủ; đóng sheet là không xem lại được.
- **Danh sách:** mỗi kết nối một hàng: tên, ứng dụng AI, "Dùng lần cuối …", "Hết hạn …"; chạm → Thu hồi (hộp xác nhận). Kết nối OAuth (S43) hiện cùng danh sách với nhãn "claude.ai".
- **Đề xuất:** Home hiện `proposal-banner` "3 đề xuất từ AI đang chờ" khi có; chạm mở S42. Mỗi `proposal-card` ghi rõ hành động (Thêm / Sửa / Xoá), ứng dụng AI, giờ đề xuất; Sửa hiện "trước → sau" theo trường; Xoá hiện Giao dịch sẽ xoá. Xác nhận ghi như S11 (snackbar "Đã lưu"), Bỏ thì thẻ biến mất (Hoàn tác 5 giây). Offline: Xác nhận vẫn chạy (ghi vào outbox như mọi lần ghi); danh sách đề xuất mới cần mạng để tới.
- **Đã đổi sau đề xuất:** thẻ có dòng cảnh báo và bản hiện tại; nút Xác nhận đổi thành "Xem lại rồi xác nhận".
- **Hết hạn / mất quyền:** thẻ quá 7 ngày biến mất; Giao dịch đích đã bị xoá → thẻ báo "Giao dịch không còn" và chỉ có Bỏ.
```

```
Section: bảng "Quyền riêng tư Quỹ riêng trên mọi bề mặt" — thêm dòng

NEW:
| Kết nối AI (MCP) của người khác | Chuyển khoản tới/từ Quỹ riêng của Lan: "Quỹ riêng của Lan" | Tên Quỹ, Số dư, Thu/Chi bên trong; đề xuất của Lan |
```

### 4.4 UX — DESIGN.md

```
Section: §Components — thêm (nhóm bề mặt cài đặt / thẻ)

NEW:
- **proposal-card** — thẻ `surface-container-low`, bo 12, padding 16: dòng đầu là nhãn hành động (`Thêm` / `Sửa` / `Xoá`, chip nhỏ; Xoá dùng `{colors.expense-text}`) + "từ <tên ứng dụng AI> · <giờ>"; thân như `transaction-row` (Sửa: mỗi trường đổi một dòng "trước → sau", trước gạch ngang `{colors.on-surface-variant}`); chân: `button-text` "Bỏ" và `button-primary` "Xác nhận". Trường AI tự suy ra (không có trong yêu cầu) có chấm `{colors.primary}` (như FR-37). Cảnh báo "đã đổi sau đề xuất": dải `{colors.error-container}` trên thân.
- **proposal-banner** — dải trên Home dưới Period card: icon `smart_toy`, "N đề xuất từ AI đang chờ", chevron; ẩn khi N = 0.
- **token-reveal** — sheet: ô mã font monospace, nền `surface-container-high`, nút Sao chép; dòng cảnh báo "Mã chỉ hiện một lần" `{colors.error}`; hai khối hướng dẫn thu gọn được.
```

### 4.5 epics.md

```
Section: Requirements Inventory — thêm sau FR-57

NEW:
FR-58 [P1] Kết nối AI qua MCP: Thành viên tạo/thu hồi kết nối (mã kết nối; giai đoạn 2 OAuth cho claude.ai), mỗi kết nối gắn một lần làm Thành viên, Chủ hộ bật/tắt cho Hộ (mặc định tắt), đồng ý riêng lần đầu.
FR-59 [P1] AI đọc sổ qua MCP: Tài khoản tiền, Danh mục, Giao dịch trong khoảng ngày, đúng phạm vi Thành viên thấy trong app; không lộ Quỹ riêng người khác; không trả Số dư/tổng.
FR-60 [P1] AI đề xuất thêm/sửa/xoá Giao dịch; Thành viên xác nhận trong app (S42), app ghi qua LedgerWriter, nguồn "AI".
```

```
Section: UX Design Requirements — thêm sau UX-DR408

NEW:
UX-DR409: **S41 Kết nối AI** — Cài đặt › Kết nối AI / Settings › AI connections: công tắc Hộ (Chủ hộ, mặc định tắt), danh sách kết nối, tạo mã (đồng ý riêng lần đầu, tên, hạn 30/90/365), thu hồi. FR-58. Phase P1. (EXPERIENCE §Kết nối AI)
UX-DR410: **S42 Đề xuất từ AI** — danh sách `proposal-card`, sửa trên thẻ, Xác nhận / Bỏ / Xác nhận tất cả; cảnh báo đã đổi sau đề xuất; hết hạn 7 ngày. FR-60. (EXPERIENCE §Kết nối AI)
UX-DR411: **S43 Trang cho phép kết nối** (OAuth, bản web) — tên ứng dụng AI, Hộ, quyền, Cho phép / Từ chối. FR-58. (EXPERIENCE §Kết nối AI)
UX-DR412: **proposal-card**, **proposal-banner** theo DESIGN §Components. (DESIGN)
UX-DR413: **token-reveal** — mã hiện một lần, Sao chép, hướng dẫn Claude Code / Claude Desktop. (DESIGN)
```

```
Section: FR Coverage Map — thêm sau FR-57

NEW:
| FR-58 | Epic 14 | Kết nối AI qua MCP |
| FR-59 | Epic 14 | AI đọc sổ qua MCP |
| FR-60 | Epic 14 | AI đề xuất, Thành viên xác nhận |
```

```
Section: ## Epic List — thêm sau Epic 13

NEW:
### Epic 14: Kết nối AI bên ngoài qua MCP
Thành viên nối Claude (hoặc AI khác hỗ trợ MCP) với sổ của mình: AI đọc sổ đúng phạm vi người đó thấy và đề xuất thêm, sửa, xoá; mọi thay đổi chỉ vào sổ khi Thành viên xác nhận trong app.
**FRs covered:** FR-58, FR-59, FR-60
```

```
Section: cuối file — Epic 14 chi tiết

NEW:
## Epic 14: Kết nối AI bên ngoài qua MCP

Thành viên nối AI của mình với OurMoney qua MCP. AI đọc sổ đúng phạm vi người đó thấy và đề xuất thay đổi; Thành viên xác nhận trong app, app ghi qua `LedgerWriter`. Quyết định của chủ sản phẩm, 06/12/2026 (sprint-change-proposal-2026-12-06-mcp.md). Chỉ có ở OurMoney, không theo Money Manager.

**FRs:** FR-58, FR-59, FR-60 · **NFR:** NFR riêng của MCP (PRD §4.16), NFR-6 · **Kiến trúc:** AD-4, AD-5, AD-6, AD-7, AD-8, AD-11, AD-20, AD-24, AD-26 · **UX-DR:** UX-DR409–UX-DR413; component `proposal-card`, `proposal-banner`, `token-reveal`

### Story 14.1: Mã kết nối AI và màn Kết nối AI

As a Thành viên,
I want tạo và thu hồi mã kết nối cho AI của mình,
So that tôi nối được Claude với sổ mà vẫn kiểm soát được quyền truy cập.

**Acceptance Criteria:**

**Given** Chủ hộ ở S41
**When** bật "Cho phép kết nối AI trong Hộ"
**Then** `households/{hid}/settings/integrations.mcp_enabled = true` (Rules: chỉ Chủ hộ ghi, có test); mặc định tắt; người khác thấy trạng thái chỉ đọc (FR-58, UX-DR409)

**Given** Hộ đã bật và Thành viên chưa từng đồng ý cho MCP
**When** chạm "Tạo mã kết nối"
**Then** app giải thích dữ liệu sổ đi tới nhà cung cấp AI do người đó chọn và ghi đồng ý qua `recordConsent` với `purpose: mcp` trước khi tiếp tục (FR-58, AD-24)

**Given** Thành viên đặt tên và hạn dùng (30/90/365 ngày, mặc định 90)
**When** xác nhận
**Then** Command `createMcpToken` tạo `mcp_tokens/{token_id}` chỉ chứa HMAC của token (pepper `MCP_TOKEN_PEPPER` trong Secret Manager), trả token `om_pat_…` một lần; `token-reveal` hiện mã, nút Sao chép, hướng dẫn Claude Code và Claude Desktop với URL máy chủ đúng flavor; quá 5 mã còn hiệu lực thì Command từ chối (FR-58, AD-26, UX-DR413)

**Given** danh sách ở S41
**When** Thành viên thu hồi một kết nối
**Then** Command `revokeMcpToken` đặt `revoked_at`; hàng biến mất; mỗi lần tạo/thu hồi một dòng `audit_log` không có token hay số tiền (AD-5)

**Given** Thành viên rời Hộ, bị xoá, xoá tài khoản, hoặc Hộ bị xoá
**When** Command tương ứng chạy
**Then** mọi token của lần làm Thành viên đó (hoặc của Hộ) bị thu hồi trong cùng job; có test Command (FR-58, AD-26)

**Given** app
**When** đọc hoặc ghi `mcp_tokens`
**Then** Rules từ chối mọi đọc/ghi từ client; có test Rules (AD-6)

### Story 14.2: Máy chủ MCP và công cụ đọc sổ

As a Thành viên dùng Claude,
I want Claude đọc được Tài khoản tiền, Danh mục và Giao dịch của tôi,
So that tôi hỏi AI về chi tiêu mà không phải xuất file.

**Acceptance Criteria:**

**Given** HTTP function `mcp` (asia-southeast1, `@modelcontextprotocol/sdk` 1.32.2, Streamable HTTP không giữ phiên, JSON)
**When** request không có hoặc có token sai, hết hạn, đã thu hồi
**Then** trả 401 kèm `WWW-Authenticate` theo đặc tả MCP; không log token (AD-26)

**Given** token hợp lệ
**When** Thành viên không còn `active`, Hộ đã xoá, tài khoản có xác ghi xoá, `settings/integrations.mcp_enabled` hoặc `config/app.mcp_enabled` đang tắt
**Then** từ chối với lỗi rõ ràng; vai trò đọc lại mỗi request; có test cho từng trường hợp (FR-58, AD-26)

**Given** `list_accounts`, `list_categories`
**When** gọi
**Then** trả Tài khoản tiền (kể cả Quỹ chung và Quỹ riêng của chính người đó, không Số dư) và Danh mục chưa ẩn, hai cấp, kèm ID; không có Quỹ riêng của người khác (FR-59, FR-13)

**Given** `list_transactions(from, to, cursor, filter)` với khoảng ≤ 366 ngày
**When** gọi
**Then** trả Giao dịch sổ chung và vùng riêng của chính người đó theo `occurred_on`, số tiền nguyên đơn vị nhỏ + mã tiền tệ, tối đa 500 dòng mỗi trang; bỏ `deleted_at`, Lịch sử sửa, bản ghi hệ thống; phía Chuyển khoản tới Quỹ riêng người khác là "Quỹ riêng của <tên Thành viên>", không đọc vùng riêng người khác; có test riêng cho Quỹ riêng (FR-59, AD-4, AD-26)

**Given** Người xem hoặc Người ghi tạm khoá
**When** liệt kê công cụ
**Then** chỉ có ba công cụ đọc (FR-58)

**Given** quá 60 lần gọi/phút trên một token
**When** gọi tiếp
**Then** trả lỗi giới hạn tần suất; ngưỡng đọc từ `config/app` (NFR MCP)

**Given** mọi lần gọi
**When** ghi log
**Then** log có cấu trúc gồm `token_id`, công cụ, số dòng, kết quả, thời gian; không số tiền, ghi chú, tên (NFR MCP)

**Given** test
**When** chạy
**Then** test dùng client của SDK gọi HTTP vào handler trên Firestore Emulator; `docs/mcp.md` ghi cách nối Claude Code (`claude mcp add --transport http … --header "Authorization: Bearer …"`) và Claude Desktop

### Story 14.3: Công cụ đề xuất thêm, sửa, xoá

As a Thành viên dùng Claude,
I want Claude đề xuất được Giao dịch mới, sửa hay xoá,
So that tôi ghi sổ bằng lời nói chuyện mà vẫn tự quyết cái gì vào sổ.

**Acceptance Criteria:**

**Given** Người ghi hoặc Chủ hộ
**When** AI gọi `propose_transaction` (Thu, Chi, Chuyển khoản; số tiền, Tài khoản tiền, Đích, Danh mục, `occurred_on`, giờ, ghi chú)
**Then** máy chủ kiểm ID tồn tại và người đó được dùng, số tiền nguyên khác 0, tiền tệ theo Tài khoản tiền, Danh mục đúng loại, Chuyển khoản không Danh mục và không khác tiền tệ; hợp lệ thì tạo `private/{membership_id}/proposals/{uuid v7}` `status: pending`, `expires_at` +7 ngày; trả ID đề xuất và câu "chờ xác nhận trong app" (FR-60, AD-26)

**Given** `propose_edit(target_id, thay đổi)` hoặc `propose_delete(target_id)`
**When** Giao dịch đích không tồn tại, đã xoá, hoặc người đó không được sửa/xoá trong app (FR-5, FR-13)
**Then** từ chối với lý do; hợp lệ thì đề xuất lưu `base_edited_at` của Giao dịch lúc đề xuất (FR-60)

**Given** phí Chuyển khoản, Trả góp, định kỳ, tách, ảnh, điều chỉnh số dư
**When** AI cố đề xuất
**Then** từ chối và nói rõ bản đầu chưa hỗ trợ (FR-60)

**Given** đã có 100 đề xuất `pending`
**When** đề xuất thêm
**Then** từ chối (FR-60)

**Given** Rules
**When** app đọc/ghi `proposals`
**Then** chỉ chủ vùng riêng đọc; client không tạo được; chủ vùng chỉ đổi `status` sang `confirmed|dismissed` và `resolved_at`; có test Rules; job theo lịch đặt `expired` cho đề xuất quá hạn (AD-6, AD-26)

**Given** mỗi đề xuất tạo
**When** ghi
**Then** một dòng `audit_log` (hành động, `token_id`, không số tiền, ghi chú) (AD-5)

### Story 14.4: Hộp "Đề xuất từ AI" và xác nhận vào sổ

As a Thành viên,
I want xem và xác nhận đề xuất của AI ngay trong app,
So that sổ chỉ đổi khi tôi đồng ý.

**Acceptance Criteria:**

**Given** có đề xuất `pending`
**When** mở Home
**Then** `proposal-banner` "N đề xuất từ AI đang chờ"; chạm mở S42 (UX-DR410, UX-DR412)

**Given** S42
**When** hiện danh sách
**Then** mỗi `proposal-card` ghi hành động, ứng dụng AI, giờ; Sửa hiện "trước → sau"; sửa được trường trên thẻ như S11; Xác nhận tất cả chỉ áp cho thẻ không có cảnh báo (FR-60)

**Given** Thành viên xác nhận đề xuất thêm
**When** lưu
**Then** use case ghi qua `LedgerWriter` với `origin: ai`, `proposal_id`, người tạo là người xác nhận; đề xuất `confirmed`; Rules nhận `origin: ai` (có test); offline vẫn ghi vào outbox (FR-60, AD-8, AD-20)

**Given** đề xuất sửa/xoá
**When** xác nhận
**Then** ghi như sửa/xoá bình thường (Lịch sử sửa, xoá mềm) với `via: ai` trong mục Lịch sử sửa; `base_edited_at` khác `edited_at` hiện tại → thẻ cảnh báo và hiện bản hiện tại, phải xem lại trước khi xác nhận (FR-60, AD-12, AD-26)

**Given** Bỏ
**When** chạm
**Then** đề xuất `dismissed`, Hoàn tác 5 giây (FR-60)

**Given** Giao dịch đích đã bị xoá hoặc người đó mất quyền
**When** mở thẻ
**Then** chỉ có Bỏ, kèm lý do

**Given** automation test
**When** chạy trên Emulator (Android và web)
**Then** luồng: tạo đề xuất qua handler MCP → banner → S42 → Xác nhận → Giao dịch có trong Sổ; có `takeScreenshot` ở banner, thẻ, sau xác nhận

### Story 14.5: Kết nối từ claude.ai bằng OAuth

As a Thành viên dùng Claude trên web hoặc điện thoại,
I want thêm OurMoney làm connector bằng cách đăng nhập và bấm Cho phép,
So that tôi không phải sao chép mã kết nối.

**Acceptance Criteria:**

**Given** function `mcp`
**When** client MCP khám phá máy chủ
**Then** `mcpAuthRouter` của SDK 1.32.2 phục vụ metadata Protected Resource (RFC 9728) và Authorization Server (RFC 8414) ở gốc origin `*.run.app`, đăng ký client tự động, `/authorize`, `/token`, `/revoke`, PKCE S256 bắt buộc; `OAuthServerProvider` lưu ở `mcp_oauth_clients|requests|codes|grants` (chỉ máy chủ, test Rules); `requireBearerAuth` nhận cả token cá nhân lẫn access token OAuth (FR-58, AD-26)

**Given** người dùng từ claude.ai được chuyển tới S43 (route của bản web)
**When** đăng nhập Firebase Auth, chọn Hộ, xem quyền (đọc, đề xuất) và bấm Cho phép
**Then** Command `approveMcpAuthorization` tạo code một lần (băm, 10 phút) gắn `uid`, `hid`, `membership_id`, client, `code_challenge`, `redirect_uri`, và trả URL chuyển về; `/token` đổi code lấy access token mờ 1 giờ và refresh token 30 ngày xoay vòng; S43 hiện tên ứng dụng AI (tự khai) kèm tên miền chuyển về và câu "Chỉ cho phép nếu bạn vừa bấm kết nối từ ứng dụng AI của mình"; đồng ý `purpose: mcp` như 14.1; Hộ chưa bật MCP → S43 báo và không cho phép; Từ chối → chuyển về với `error=access_denied` (UX-DR411)

**Given** S41
**When** xem danh sách
**Then** kết nối OAuth hiện với nhãn "claude.ai" và thu hồi được; thu hồi vô hiệu cả refresh token; các Command thu hồi của 14.1 thu hồi cả grant (FR-58)

**Given** redirect URI
**When** đăng ký client
**Then** chỉ nhận `https` (và `http://localhost`, `http://127.0.0.1` cho client trên máy); client không dùng sau 30 ngày bị dọn; có test cho redirect lạ, code dùng lại, PKCE sai, refresh token dùng lại, grant đã thu hồi; test luồng đầy đủ dùng phía client OAuth của SDK, bước trình duyệt thay bằng gọi thẳng `approveMcpAuthorization` trên Emulator (AD-26)

**Given** connector trên claude.ai
**When** thêm URL máy chủ `dev`
**Then** Vuong kiểm tay luồng thêm connector, hỏi đọc, tạo đề xuất trên gói Claude đang dùng; ghi kết quả vào Verification của spec
```

## 5. Bàn giao triển khai

- **Phạm vi:** Moderate — thêm FR, AD, một epic mới vào backlog; không đổi epic khác.
- **Người nhận:**
  - Tài liệu (ngay, nhánh `docs/mcp-server`): áp dụng §4 vào PRD, spine, EXPERIENCE.md, DESIGN.md, epics.md; chạy `bmad-sprint-planning` để thêm `epic-14` và 5 story; PR docs-only, merge khi pipeline Epic 6 không ở giữa một phiên `claude -p`.
  - Developer (pipeline `run_epic.sh 14 --batch`): 14.1 → 14.5, theo thứ tự Vuong chốt (§3). Story 14.1 cần secret `MCP_TOKEN_PEPPER` trên `dev` (14.5 dùng lại, không cần khoá ký) — tạo secret trên `dev` được phép; trên `prod` là việc "Ask Vuong".
  - Vuong: chốt thứ tự Epic 14; bật MCP cho Hộ trên `dev` để thử; kiểm connector claude.ai trên gói Claude đang dùng ở 14.5.
- **Tiêu chí thành công:** Claude Code và Claude Desktop nối được bằng mã kết nối trên `dev`; AI đọc đúng phạm vi (test Quỹ riêng người khác xanh); đề xuất của AI chỉ vào sổ sau khi xác nhận; thu hồi và rời Hộ làm kết nối ngừng ngay; log không có số tiền hay tên; mọi test (Flutter, Rules, Functions, automation Android) xanh.
