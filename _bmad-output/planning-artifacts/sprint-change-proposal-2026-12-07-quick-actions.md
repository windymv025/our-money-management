# Sprint Change Proposal — Lối tắt ghi nhanh từ ngoài app (Epic 12)

- **Ngày:** 07/12/2026
- **Người quyết định:** Vuong (chủ sản phẩm)
- **Chế độ duyệt:** Batch
- **Trạng thái:** đã duyệt (Vuong, 07/12/2026): năm bề mặt ở §1 vào Epic 12. Các điểm còn lại là giả định, cần Vuong xác nhận (§6). Đã áp dụng vào PRD, spine, EXPERIENCE.md, DESIGN.md, epics.md, `sprint-status.yaml`.
- **Phân loại:** Moderate (thêm 3 story vào Epic 12, sửa AC Story 12.2 và 12.4; thêm AD-28 và `quick_actions` vào spine; không đổi phạm vi MVP)

## 1. Tóm tắt vấn đề

**Nguồn:** yêu cầu của chủ sản phẩm (07/12/2026): "tôi cần app có hỗ trợ một số widget trên màn hình nền và thanh thông báo để người dùng thao tác nhanh với app". Loại: yêu cầu mới từ người dùng.

**Đã có trong kế hoạch:** widget màn hình chính (FR-22; Story 12.4 widget ghi nhanh S38, 12.5 widget tổng S39, 13.3 độ trong suốt) và nhắc ghi sổ (FR-56; Story 12.2 Android, 12.3 web). Epic 12 còn `backlog`, chưa story nào được làm.

**Chưa có:** mọi lối vào ghi nhanh khác ngoài widget; mỗi bề mặt mở form theo cách riêng (chưa có quy tắc chung cho khoá app, Vai trò, đăng xuất).

**Quyết định của chủ sản phẩm (07/12/2026):** thêm cả năm bề mặt vào Epic 12, thành story mới sau 12.5:

1. Thông báo ghi nhanh trên thanh thông báo Android (nút Chi / Thu / Chuyển khoản), bật/tắt trong Cài đặt.
2. Ô Cài đặt nhanh (Quick Settings tile) mở form ghi.
3. Lối tắt khi nhấn giữ biểu tượng app (`quick_actions`): Ghi Chi, Ghi Thu, Chuyển khoản.
4. Nút "Ghi ngay" trên thông báo nhắc ghi sổ (Story 12.2, Android).
5. `shortcuts` trong web app manifest cho bản web đã cài (Android Chrome; iOS không hỗ trợ).

**Money Manager 4.13.3:** tài liệu dự án không ghi Money Manager có ghi nhanh từ thanh thông báo hay không → **chưa rõ**, kiểm tra trên máy đang dùng MM. Ô Cài đặt nhanh và lối tắt biểu tượng app là phần riêng của OurMoney.

## 2. Phân tích ảnh hưởng

### Checklist

| Mục | Trạng thái | Ghi chú |
|---|---|---|
| 1.1 Story kích hoạt | [x] | Không có; yêu cầu mới của chủ sản phẩm |
| 1.2 Vấn đề cốt lõi | [x] | Thêm lối vào ghi nhanh từ ngoài app, dùng chung một cổng |
| 1.3 Bằng chứng | [x] | Xem §1; route S11 `/transaction/new/<kind>` đã có trong `lib/app/router.dart`; `web/manifest.json` chưa có `shortcuts` |
| 2.1 Epic hiện tại | [x] | Pipeline đang chạy Epic 8 → 14; Epic 12 chưa bắt đầu, nên thêm story không đụng việc đang làm |
| 2.2 Thay đổi cấp epic | [x] | Epic 12: thêm Story 12.6–12.8; sửa AC 12.2 (cổng chung + "Ghi ngay") và 12.4 (đi qua cổng) |
| 2.3 Epic tương lai | [x] | Epic 13 (13.3 độ trong suốt widget): không đổi. Epic 14: không liên quan |
| 2.4 Epic thừa / epic mới | [N/A] | Không |
| 2.5 Thứ tự epic | [x] | Giữ nguyên; story mới chạy cuối Epic 12 |
| 3.1 PRD | [!] | FR-22 (khối "Lối tắt ghi nhanh"), FR-56 ("Ghi ngay"), NFR-3, danh sách P3, §13 |
| 3.2 Kiến trúc | [!] | AD-1 (thêm bề mặt native), **AD-28 mới**, §Stack `quick_actions` 1.1.1, tên tính năng `quick_entry`, bản đồ năng lực |
| 3.3 UX | [!] | EXPERIENCE: S44–S46, S11, S34, HV-13, §State quyền, **HV-23**. DESIGN.md: một mục icon cho bề mặt ngoài app |
| 3.4 Tài liệu khác | [x] | `web/manifest.json`, `AndroidManifest.xml` sửa trong story; CI không có Android → phần native có bước kiểm tay |
| 4.1 Điều chỉnh trực tiếp | [x] | Khả thi, chọn |
| 4.2 Rollback | [N/A] | Không |
| 4.3 Xem lại MVP | [N/A] | MVP không đổi |

### Epic và story

- **Story 12.2 (sửa):** thêm nút "Ghi ngay"; là story đầu tiên mở S11 từ ngoài app nên dựng luôn **cổng lối vào ghi nhanh** (AD-28) dùng lại ở 12.4, 12.6–12.8; thêm AC test và kiểm tay.
- **Story 12.4 (sửa nhẹ):** nút widget đi qua cổng của 12.2.
- **Story 12.6 mới:** Thông báo ghi nhanh trên thanh thông báo Android.
- **Story 12.7 mới:** Ô Cài đặt nhanh "Ghi Chi" trên Android.
- **Story 12.8 mới:** Lối tắt ghi nhanh trên biểu tượng app (Android và bản web) — gộp `quick_actions` và `shortcuts` của manifest vì cùng là lối tắt trên biểu tượng app.

### Tài liệu

- **PRD:** FR-22 thêm khối "Lối tắt ghi nhanh" (ba bề mặt, Vai trò, riêng tư, MM chưa rõ); FR-56 thêm "Ghi ngay"; NFR-3 và danh sách P3 (iOS) ghi giới hạn nền tảng; §13 dòng FR-22.
- **Spine:** AD-1 nêu thêm bề mặt native; AD-28; §Stack; Consistency Conventions thêm `quick_entry`; bản đồ năng lực thêm một dòng và AD-28 cho widget.
- **EXPERIENCE.md:** S11 (điểm vào), S44–S46, nội dung S34 (nhóm "Ghi nhanh"), §State "Quyền thông báo bị từ chối", HV-13 (Android: "Ghi ngay"), HV-23.
- **DESIGN.md:** mục "Lối tắt ghi nhanh ngoài app" (icon, chữ) sau `widget`.
- **epics.md:** bản sao FR-22, FR-56; UX-DR416–UX-DR420 (UX-DR414 bỏ trống có chủ đích); mô tả Epic 12 ở Epic List và đầu Epic 12; FR Coverage FR-22, FR-56; thứ tự phụ thuộc AD; Story 12.2, 12.4 sửa; Story 12.6–12.8.
- **sprint-status.yaml:** thêm `12-6-…`, `12-7-…`, `12-8-…` ở `backlog` (qua `bmad-sprint-planning`); `epic-12` vẫn `backlog`; giữ nguyên `last_updated`.

### Kỹ thuật

- Thêm `quick_actions` 1.1.1 (pub.dev 07/12/2026); `flutter_local_notifications` đã có trong §Stack (Story 12.2 thêm vào `pubspec.yaml`).
- Kotlin: `TileService`, `BroadcastReceiver` (`BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`); quyền `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`. Mã native chỉ đọc nhãn và cờ "được ghi" trong kho trên máy, mở `MainActivity` bằng intent tường minh; không đọc, không ghi sổ (AD-1).
- Không có Command mới, không đổi Rules.

## 3. Hướng đi đề xuất

**Điều chỉnh trực tiếp:** ba story mới trong Epic 12, sửa AC 12.2 và 12.4, thêm AD-28.

**Một cổng cho mọi lối vào (AD-28):** mọi bề mặt chỉ mang một location của router (`/transaction/new/<kind>` + `source`, `template` chỉ cho widget). Một hàm trong `lib/app/` kiểm danh sách cho phép, rồi `redirect` của router áp cổng (đăng nhập, đồng ý, có Hộ, Vai trò được ghi); khoá app là lớp S6 phủ lên form. Lý do: năm bề mặt cộng widget và nhắc là bảy lối vào; không có cổng chung thì mỗi story tự xử lý khoá app và Người xem theo một kiểu, dễ sót. Location là đường dẫn router sẵn có nên bản web (manifest) và Android dùng cùng một dạng.

**Thông báo không phải foreground service:** không có việc nền nào để giữ; Android 14+ cho vuốt bỏ mọi thông báo không phải FGS, nên ghi rõ hành vi: hiện lại sau khởi động lại / cập nhật (receiver Kotlin) và lần mở app kế tiếp sau khi bị vuốt bỏ.

**Lối tắt động:** `quick_actions` đặt lối tắt từ Dart sau đăng nhập, theo Vai trò và ngôn ngữ, gỡ khi mất quyền; lối tắt tĩnh không theo được Vai trò hay ngôn ngữ. Lối tắt đã ghim không gỡ được, nên cổng AD-28 là lớp chặn cuối.

- **Công sức:** 12.2 thêm vừa phải (cổng + một nút); 12.6 vừa (dịch vụ thông báo, luồng quyền, receiver Kotlin); 12.7 nhỏ–vừa (Kotlin); 12.8 nhỏ–vừa (`quick_actions`, manifest, test web).
- **Rủi ro:** thấp–vừa. (1) Phần native chỉ kiểm tay trên máy thật (CI không có Android; QA epic chỉ chạy Android với `--android-qa`) → mỗi story có AC kiểm tay trong Verification. (2) Cách Flutter nhận intent (deep link của engine hay method channel) phải chọn ở 12.2 và dùng lại; nếu deep link của engine, không khai scheme công khai để app khác không mở được form. (3) Nếu pipeline đã cắt nhánh Epic 12 trước khi PR này merge, nhánh đó không thấy story mới → merge PR này trước khi Epic 12 chạy.
- **Ảnh hưởng tiến độ:** thêm 3 story vào Epic 12; không đổi mốc khác.

## 4. Đề xuất sửa chi tiết

Văn bản đầy đủ đã áp vào từng file; dưới đây là trước/sau của các chỗ chính.

### 4.1 PRD

```
Section: #### FR-22 — sau gạch "Widget tuân theo quy tắc riêng tư…"
NEW (thêm khối):
- **Lối tắt ghi nhanh** (quyết định của chủ sản phẩm, 07/12/2026): mọi bề mặt chỉ mở form, không tự ghi; theo Vai trò, khoá app, riêng tư như widget; không số tiền hay tên.
  - Thông báo ghi nhanh (Android): nút Chi, Thu, Chuyển khoản; bật/tắt trong Cài đặt, theo thiết bị, mặc định tắt; hiện lại sau khởi động lại, cập nhật, và lần mở app kế tiếp nếu bị vuốt bỏ; quyền thông báo như FR-56. [ASSUMPTION]
  - Ô Cài đặt nhanh (Android): "Ghi Chi". [ASSUMPTION: một ô]
  - Lối tắt biểu tượng app: Android "Ghi Chi", "Ghi Thu", "Chuyển khoản", ghim được; bản web đã cài trên Android Chrome "Ghi Chi", "Ghi Thu"; Safari iPhone không có. [ASSUMPTION: tên tiếng Việt cho bản web]
  - Người xem, Người ghi tạm khoá: không có thông báo và lối tắt Android; ô hiện "Chỉ xem"; lối tắt đã ghim hoặc của bản web về Home kèm lời báo. [ASSUMPTION]
  - Money Manager có ghi nhanh từ thanh thông báo hay không: chưa rõ [ASSUMPTION: kiểm tra trên máy đang dùng MM].
```

```
Section: #### FR-56 — sau gạch "Nội dung nhắc…"
NEW: - Trên app Android, nhắc có thêm nút "Ghi ngay" mở form ghi Chi (quyết định của chủ sản phẩm, 07/12/2026); chỉ mở form, khoá app bật thì mở khoá trước.
```

```
Section: NFR-3
OLD: … trừ: widget (chỉ app mobile), …
NEW: … trừ: widget, thông báo ghi nhanh và ô Cài đặt nhanh (chỉ app Android ở P1; iOS từ P3), lối tắt trên biểu tượng app (app Android; bản web đã cài chỉ trên Android Chrome, không có trên Safari iPhone), …
```

```
Section: P3 — Nền tảng
OLD: app iOS (kèm Sign in with Apple ở FR-1, widget iOS ở FR-22).
NEW: app iOS (kèm Sign in with Apple ở FR-1, widget iOS và lối tắt trên biểu tượng app iOS ở FR-22).
```

§13 dòng FR-22: thêm các giả định của khối mới.

### 4.2 Kiến trúc — ARCHITECTURE-SPINE.md

```
Section: AD-1
OLD: Mã native (widget Android, Kotlin) không bao giờ ghi dữ liệu.
NEW: Mã native (widget Android, thông báo ghi nhanh, ô Cài đặt nhanh, Kotlin) không bao giờ ghi dữ liệu.
```

```
NEW — AD-28 Lối vào ghi nhanh từ ngoài app (sau AD-27):
- Mọi bề mặt chỉ mang một location: `/transaction/new/<expense|income|transfer>`, tuỳ chọn `template` (chỉ widget), `source=<widget|reminder|notification|tile|shortcut|pwa>`.
- `quick_actions` type và payload thông báo = location; Kotlin mở `MainActivity` bằng intent tường minh, không scheme công khai; manifest web dùng location làm `url`; cách nhận intent chọn ở Story 12.2.
- Một hàm trong `lib/app/` kiểm danh sách cho phép; `redirect` của router là nơi duy nhất áp cổng; khoá app là lớp S6 phủ lên form.
- Nhãn và cờ "được ghi" cho mã native nằm trong kho trên máy (cùng kho widget), dọn khi đăng xuất/rời Hộ/xoá tài khoản; lúc đó gỡ thông báo và lối tắt động.
- Thông báo ghi nhanh không phải foreground service; receiver khởi động lại chỉ đọc cờ và nhãn.
- Test: unit test danh sách cho phép và từng cổng; phần native kiểm tay trên máy thật.
```

```
Section: ## Stack
NEW (thêm dòng): | quick_actions (thêm 07/12/2026: lối tắt biểu tượng app, AD-28; kiểm tra pub.dev 07/12/2026) | 1.1.1 |
```

```
Section: Consistency Conventions, dòng Thư mục
NEW: thêm tên tính năng `quick_entry` (sau `widget`).
```

```
Section: Capability → Architecture Map
OLD: | Widget Android (FR-22) | `widget`; `home_widget` (chỉ đọc, mở form) | AD-1, AD-15 |
NEW: | Widget Android (FR-22) | … | AD-1, AD-15, AD-28 |
     | Lối tắt ghi nhanh: thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app, `shortcuts` bản web, nút "Ghi ngay" của nhắc (FR-22, FR-56) | `quick_entry`, `reminders`; `flutter_local_notifications`, `quick_actions`, `TileService` và receiver Kotlin, `web/manifest.json` | AD-1, AD-15, AD-28 |
```

### 4.3 UX

```
EXPERIENCE.md — Danh mục bề mặt
S11, cột Mobile: thêm "thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app (HV-23)".
NEW: | S44 | Thông báo ghi nhanh (nút Chi · Thu · Chuyển khoản) | thanh thông báo Android; bật ở Cài đặt › Ghi nhanh | — | FR-22 | HV-23 |
NEW: | S45 | Ô Cài đặt nhanh "Ghi Chi" | bảng Cài đặt nhanh Android | — | FR-22 | HV-23 |
NEW: | S46 | Lối tắt biểu tượng app … | nhấn giữ biểu tượng app; ghim ra màn hình chính | — | FR-21, FR-22 | HV-23 |
Nội dung S34: thêm nhóm "Ghi nhanh (chỉ app Android; Chủ hộ, Người ghi): công tắc Thông báo ghi nhanh, Thêm ô vào Cài đặt nhanh" sau Nhắc ghi sổ.
§State "Quyền thông báo bị từ chối": bề mặt thêm "S34 › Ghi nhanh".
HV-13 dòng Android: thêm nút "Ghi ngay" → S11 tab Chi.
NEW — HV-23 Lối tắt ghi nhanh từ ngoài app: bảng Cài đặt › Ghi nhanh · Quyền (hộp thoại giải thích "OurMoney cần quyền thông báo để hiện nút ghi nhanh. Thông báo không chứa số tiền hay tên." → hộp thoại hệ thống; từ chối → "Thông báo đang bị tắt cho OurMoney" + "Mở cài đặt hệ thống") · S44 · S45 · S46 · Cổng khi mở · Đăng xuất, rời Hộ, bị xoá.
```

```
DESIGN.md — §Components, sau `widget`
NEW: - **Lối tắt ghi nhanh ngoài app** — hệ thống vẽ khung; icon nhỏ thông báo và ô Cài đặt nhanh: glyph Rounded đơn sắc `edit_square` [ASSUMPTION]; nút thông báo chỉ chữ; icon lối tắt: glyph của loại trên vòng tròn `primary-container`; bản web PNG 96×96 [ASSUMPTION]; không dùng màu Thu/Chi.
```

### 4.4 epics.md

```
FR-22, FR-56 (bản sao trong Requirements Inventory): thêm như PRD, rút gọn.
UX-DR416 S44 · UX-DR417 S45 · UX-DR418 S46 · UX-DR419 Lối vào ghi nhanh (cổng) · UX-DR420 Nút "Ghi ngay" (UX-DR414 vẫn bỏ trống).
Epic List › Epic 12 và đầu Epic 12: mô tả thêm lối tắt ghi nhanh; Kiến trúc thêm AD-28; UX-DR thêm UX-DR416–UX-DR420.
FR Coverage: FR-22 thêm "lối tắt ghi nhanh … (Story 12.6–12.8, thêm 07/12/2026)"; FR-56 thêm "nút Ghi ngay trên Android".
Thứ tự phụ thuộc AD: thêm "AD-1, AD-15 → AD-28".
```

```
Story 12.2 — AC "đến giờ … chạm mở S11"
OLD: … chạm mở S11 (qua S6 nếu khoá bật) (FR-56, UX-DR339)
NEW: … chạm mở S11 (qua S6 nếu khoá bật); thông báo có một nút "Ghi ngay" mở S11 tab Chi (FR-56, UX-DR339, UX-DR420)
NEW AC: cổng lối vào ghi nhanh (AD-28) dựng ở story này: danh sách cho phép, redirect áp cổng (S1, S2, S3, Home + snackbar cho Người xem), S6 phủ lên form, app lạnh và chạy nền; unit test.
NEW AC: test thông báo qua fake plugin; kiểm tay trên máy Android thật.
```

```
Story 12.4 — AC nút widget
OLD: **Then** mở S11 đúng tab; mỗi nút có nhãn đọc ("Ghi Chi") (FR-22, UX-DR367)
NEW: **Then** mở S11 đúng tab qua lối vào ghi nhanh của Story 12.2 (AD-28); mỗi nút có nhãn đọc ("Ghi Chi") (FR-22, UX-DR367, UX-DR419)
```

```
NEW — Story 12.6: Thông báo ghi nhanh trên thanh thông báo Android (8 AC)
Công tắc + luồng quyền; nội dung thông báo không dữ liệu sổ; nút → S11 qua cổng; hiện lại sau khởi động lại / cập nhật / mở app; quyền bị tắt sau; gỡ khi đăng xuất hay mất quyền ghi; đổi ngôn ngữ; test + kiểm tay + kiểm tra Money Manager.

NEW — Story 12.7: Ô Cài đặt nhanh "Ghi Chi" trên Android (5 AC)
TileService + thêm ô; chạm (mở khoá máy, intent tường minh, cổng); "Chỉ xem" theo cờ "được ghi"; dọn khi đăng xuất; test + kiểm tay.

NEW — Story 12.8: Lối tắt ghi nhanh trên biểu tượng app (Android và bản web) (6 AC)
`quick_actions` động theo đăng nhập, Vai trò, ngôn ngữ; chạm lối tắt → cổng; gỡ khi mất quyền, lối tắt đã ghim bị chặn ở cổng; `shortcuts` manifest; mở offline qua service worker; test (unit, manifest, automation web) + kiểm tay.
```

Văn bản đầy đủ: `epics.md` › Epic 12.

## 5. Bàn giao triển khai

- **Phạm vi:** Moderate — thêm story vào backlog, sửa tài liệu; Developer agent triển khai qua pipeline.
- **Tài liệu (nhánh `docs/quick-actions-epic-12`):** commit cục bộ, chưa push. Vuong push và mở PR docs-only, merge **trước khi** pipeline bắt đầu Epic 12 và khi pipeline không ở giữa một phiên `claude -p`.
- **Developer (pipeline):** Epic 12 chạy theo thứ tự 12.1 → 12.8 như bình thường. Nên chạy Epic 12 với `--android-qa` (hoặc kiểm tay trên máy thật theo Verification của 12.2, 12.6–12.8) vì phần native không có trong CI.
- **Tiêu chí thành công:** từ thanh thông báo, ô Cài đặt nhanh, lối tắt biểu tượng app, nút "Ghi ngay" và lối tắt bản web đã cài, Chủ hộ/Người ghi tới S11 đúng tab trong một chạm (qua S6 nếu khoá bật); Người xem không vào được form; không bề mặt nào hiện số tiền hay tên; thông báo ghi nhanh còn sau khởi động lại và cập nhật app; mọi test xanh và các bước kiểm tay trên máy thật đạt.

## 6. Giả định cần Vuong xác nhận

1. Thông báo ghi nhanh mặc định tắt, cài theo thiết bị (không đồng bộ giữa các máy).
2. Chạm thân thông báo ghi nhanh mở S11 tab Chi.
3. Bị vuốt bỏ (Android 14+) thì chỉ hiện lại lần mở app kế tiếp, không hiện lại ngay.
4. Ô Cài đặt nhanh là một ô "Ghi Chi", không có bộ chọn loại; có hàng "Thêm ô vào Cài đặt nhanh" trong Cài đặt.
5. Lối tắt Android là lối tắt động (đặt sau đăng nhập, theo Vai trò và ngôn ngữ), không phải tĩnh.
6. Tên lối tắt của bản web cố định bằng tiếng Việt ("Ghi Chi", "Ghi Thu"), vì manifest không theo Ngôn ngữ giao diện.
7. Người xem / Người ghi tạm khoá: không có thông báo và lối tắt Android; ô hiện "Chỉ xem"; lối tắt đã ghim hoặc của bản web đưa về Home kèm "Vai trò Người xem không ghi được Giao dịch".
8. Mở lối tắt khi chưa đăng nhập: sau đăng nhập về Home, không tự mở lại form.
9. Mở lối tắt khi đang có form khác: form mới mở chồng lên, bản nháp form cũ giữ như §S11 › Bản nháp.
10. Icon: `edit_square` cho thông báo và ô; glyph của loại trên vòng tròn `primary-container` cho lối tắt.
11. Nút "Ghi ngay" chỉ trên nhắc của app Android; nhắc Web Push (Story 12.3) không có nút.
12. Money Manager 4.13.3 có ghi nhanh từ thanh thông báo hay không: chưa rõ, kiểm tra trên máy đang dùng MM; nếu có, đối chiếu hành vi với Story 12.6.
