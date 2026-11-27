---
title: Implementation readiness — OurMoney P1
date: 2026-11-26
verdict: CONCERNS
decision: Tạo sprint-status ngay, vá kế hoạch sau (Vương, 26/11/2026)
inputs:
  - prds/prd-our-money-management-2026-11-24/prd.md (+ addendum.md)
  - architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md
  - ux-designs/ux-our-money-management-2026-11-24/DESIGN.md, EXPERIENCE.md
  - epics.md (13 epic, 87 story)
status_file: ../implementation-artifacts/sprint-status.yaml
---

# Implementation readiness — OurMoney P1

**Kết luận: CONCERNS.** Độ phủ yêu cầu tốt: mọi FR P1 có story với AC thật sự phủ; inventory khớp PRD (39 FR P1, 7 P2, 11 P3; không mất, không bịa); D-1..D-7 đều nằm trong AC; mọi tham chiếu AD-n, Command, đường dẫn Firestore, `AccountRef`, component và UX-DR đều có thật. Còn các quyết định chưa ghi và lỗi thứ tự dưới đây. Mỗi mục cần vá **trước khi bắt đầu epic ghi ở cột "Chặn"**.

Cách vá gợi ý: mục chạm nhiều tài liệu → `bmad-correct-course`; mục chỉ chạm spine → `bmad-architecture` (update); mục chỉ chạm story → sửa `epics.md` rồi chạy lại `bmad-sprint-planning` để gộp key mới.

Dòng tham chiếu `epics.md:N` và `spine:N` theo bản ngày 26/11/2026.

> **Cập nhật 27/11/2026:** R1–R7 đã vá theo [sprint-change-proposal-2026-11-27.md](sprint-change-proposal-2026-11-27.md) (đã duyệt). `applicationId` = `com.ourmoney.app`; tên hiển thị và tên miền vẫn mở tới trước Epic 5. Story mới: 1.2b, 3.3b. Còn mở: R8–R32.

## Ảnh hưởng Sprint 1 (Epic 1–3)

| # | Mức | Chặn | Vấn đề | Bằng chứng | Cách vá |
|---|---|---|---|---|---|
| R1 | BLOCKER | Story 1.1 | Q1 (tên app, tên miền, `applicationId`) chưa chốt. Story 1.1 build và ký AAB; package id không đổi được sau lần upload Play đầu tiên. Cũng chặn 1.9 (manifest PWA), 5.5, 5.6. | epics.md:1770 | Vương chốt Q1; thêm AC ghi package id vào 1.1 |
| R2 | CONCERN | Story 1.1 | 1.1 cần Firebase `dev` (preview Cloudflare trỏ `dev`, kiểm Crashlytics web SDK) nhưng project chỉ tạo ở 1.2. | epics.md:1969, 1974, 1986 | Đổi thứ tự 1.1↔1.2 hoặc chuyển hai AC sang 1.2 |
| R3 | CONCERN | Story 1.6, 2.1 | `Result<T, Failure>` và helper UUID v7/v5 chỉ định nghĩa ở 3.1, nhưng 1.6 trả `Failure`, 2.1 sinh UUID v7. | epics.md:2129, 2252, 2474 | Chuyển các helper này vào 1.1/1.2 |
| R4 | CONCERN | Story 1.2 | Story quá lớn: 2 project Firebase, App Check, Emulator, harness test Rules, khuôn Command + audit log, CI deploy, cảnh báo giám sát (AC cảnh báo còn mơ hồ). | epics.md:1976–2004 | Tách đôi |
| R5 | BLOCKER | Epic 3 (3.3, 3.12) | Outbox trên máy vs hàng đợi ghi offline của Firestore: AD-20 chỉ nói "tới khi máy chủ xác nhận". Firestore tự gửi lại sau khởi động lại; nếu outbox cũng gửi lại, AD-12 từ chối `update` lần hai (`edited_at` không mới hơn) → lỗi "bản sửa cũ hơn" giả. Chưa ghi: cách phân loại lý do từ chối khi Firestore chỉ trả `permission-denied` (review-v2-recheck M-3); cách máy biết bản sửa đã nhận bị ghi đè sau (UX-DR255). | spine:222, 326–330; epics.md:2509, 2764 | Bổ sung AD-20/AD-12 trong spine |
| R6 | CONCERN | Story 3.3 | Story quá lớn: outbox bền, delta sync + đối soát, UI số chờ, tích hợp đăng xuất, danh sách bị từ chối, outbox của Hộ đã rời, banner Safari 24h. | epics.md:2502–2531 | Tách đôi |
| R7 | CONCERN | Story 3.16 | "Khôi phục không giới hạn thời gian" (FR-7) mâu thuẫn AD-12 (restore ≤ 30 ngày); chưa ghi ngoại lệ Rules cho Tài khoản tiền. | epics.md:2845; spine:223 | Chốt một bên, sửa spine hoặc story |

## Trước Epic 5 — cổng phát hành

| # | Mức | Vấn đề | Bằng chứng | Cách vá |
|---|---|---|---|---|
| R8 | BLOCKER | Thời hạn giữ bằng chứng đồng ý (`consents/{id}`) sau khi xoá tài khoản (CR-1, NĐ 356) còn mở; 5.4 `deleteAccount` không nói xoá hay giữ. | epics.md:808, 3082–3085, 3108 | Vương chốt (pháp lý); thêm AC vào 5.4 |
| R9 | CONCERN | Không story nào cấu hình sao lưu prod (hằng ngày giữ 14 ngày + PITR 7 ngày), nhưng 5.3 hứa dữ liệu rời backup ≤ 14 ngày; 5.6 tập dượt khôi phục trên `dev`, nơi không có backup. | epics.md:568, 816, 3062, 3125 | Thêm AC sao lưu (1.2 hoặc 5.x) |
| R10 | CONCERN | Không ai phụ trách: tài khoản Google Play developer, upload/signing key, lần upload AAB thủ công đầu tiên (Play thường bắt buộc trước khi job API đẩy được); tài khoản, API token và tên miền Cloudflare. | epics.md:3128–3130 | Thêm bước chuẩn bị có owner |
| R11 | MINOR | Checklist phát hành 5.6 chạy trước khi có Quỹ riêng, không chạy lại sau Epic 6. Danh sách quyết định của Epic 5 lệch giữa Epic List (D-2/D-4) và thân epic (D-2/D-3/D-4). | epics.md:1898, 3001 | Sửa epics.md |

## Trước Epic 6 — Quỹ riêng

| # | Mức | Vấn đề | Bằng chứng | Cách vá |
|---|---|---|---|---|
| R12 | CONCERN | Quyền sửa/xoá Chuyển khoản vào Quỹ riêng: 6.3, EXPERIENCE và PRD cho chủ Quỹ toàn quyền; AD-3 nói chỉ người tạo. `transfer_side` "chỉ-cho-tạo" nhưng lại được dọn và ghim lại khi restore. | epics.md:146, 3214; EXPERIENCE:519; spine:87, 91, 173 | Chốt, sửa spine hoặc story |
| R13 | CONCERN | Thời điểm ghim Quỹ nhận mâu thuẫn ("tại lúc lưu" vs "xác định khi đồng bộ"); tỷ giá dùng cho `to_fx_to_main` khi ghim chưa ghi. | epics.md:3205, 3209 | Sửa 6.3 + spine |
| R14 | CONCERN | Không story nào ghi `accepts_private_transfers`, `private_receiving_currency`; "có Quỹ riêng" trong bộ chọn người nhận không suy được từ phía người khác; mục đích `private_receiving_currency` chưa nói. | epics.md:636, 716, 3199; spine:363 | Thêm AC vào 6.1 |
| R15 | CONCERN | AC đa tiền tệ của 6.3 cần Tiền tệ phụ (7.8); 7.9 không kiểm lại phần ghim Quỹ riêng. | epics.md:3209, 3412 | Chuyển AC sang 7.9 |

## Trước Epic 7–10

| # | Mức | Chặn | Vấn đề | Bằng chứng | Cách vá |
|---|---|---|---|---|---|
| R16 | BLOCKER | Epic 7 (7.4), 3.11, 11.2 | UX-Q9: đổi Tài khoản tiền/số tiền/xoá khoản Chi gốc của Trả góp → chặn hay huỷ kế hoạch. Hạn chốt là "trước epics" nhưng vẫn mở. | epics.md:1612 | Vương chốt; thêm AC |
| R17 | CONCERN | Epic 7 (7.8) | Nguồn tỷ giá tự động chưa chọn (chỉ nói "quyết trong story FR-11"); tỷ giá dùng quy đổi số dư ban đầu không có trường lưu (AD-10 chỉ có hai trường FX). | epics.md:3418–3420, 3431; spine:193 | Thêm AC chọn nguồn; sửa AD-10 |
| R18 | CONCERN | Epic 8 | `created_by = rule.created_by` ghi từ máy người khác chưa có ngoại lệ Rules chống mạo danh; sửa lịch của rule làm mất lần lặp đã đến hạn mà chưa sinh (review M-5). | epics.md:3488, 3527; spine:212 | Bổ sung AD-13 |
| R19 | BLOCKER | Epic 9 | Chưa có file xuất Money Manager thật (9.2 giả định đã có trong bộ test); hạn lấy file lệch nhau: "trước tầng 3" vs "trước Epic 9". | epics.md:272, 1660, 1915, 3558, 3598 | Vương lấy file; thống nhất hạn |
| R20 | BLOCKER | Epic 9 (9.4) | Nhập lại sau hoàn tác: `create` trùng ID bị từ chối và `LedgerWriter` coi là thành công → bỏ qua âm thầm; `restore` chỉ trong 30 ngày và mang lại `import_batch_id` cũ. | epics.md:3640–3642; spine:219, 223 | Sửa AD-25/AD-12 |
| R21 | BLOCKER | Epic 10 (10.1) | "Nhãn Kỳ" dùng làm ID Ngân sách (UUID v5) chưa định nghĩa định dạng, và Kỳ bắt đầu ngày 25 mang tên tháng nào; 10.1 lại yêu cầu hạn mức giữ nguyên khi đổi ngày bắt đầu Kỳ. | spine:153 (`(category_id, nhãn Kỳ)`); epics.md:3662, 3670 | Định nghĩa trong spine |

## Nhỏ (vá khi chạm tới)

- R22 — 10 hành vi Money Manager chưa kiểm trên app thật (mục #1, #2 lẽ ra kiểm trước kiến trúc); ảnh hưởng 3.4, 4.1, 4.3, 7.3, 7.5, 7.7, 7.9, 8.2, 8.4. Mặc định đã ghi nên chỉ là rủi ro làm lại. (epics.md:1738–1751)
- R23 — NFR-5 (quy mô) và NFR-10 (crash-free ≥ 99,5%) chỉ có ở đầu epic, không có AC đo được. (epics.md:1942, 2446)
- R24 — Xu hướng (10.3) cố định cửa sổ 6 Kỳ, không đổi được loại khoảng như MM. (epics.md:1708, 3704)
- R25 — File xuất thiếu thiết lập "Chuyển khoản tính như Chi" (FR-50; prd.md:525).
- R26 — Nhãn "Quỹ riêng" vs "Quỹ riêng của <tên>" trong app không thống nhất giữa FR-6/FR-15 và FR-13 (D-3 chỉ chốt cho file xuất).
- R27 — Làm tròn khi bàn phím số chia trong VND (UX-Q12) chưa có AC ở 3.7.
- R28 — Cách lưu/băm PIN (nhất là web) và quy tắc khoá khi nhập sai chưa ghi (12.1; spine:539).
- R29 — Chỗ lưu `policy_version` hiện hành chưa ghi (1.6; `config/app` chỉ có `min_write_schema`).
- R30 — Story 2.7 thay "lưu trữ ẩn danh" của EXPERIENCE mà không có D-entry; UX-DR277/340/380, EXPERIENCE:685 còn chữ cũ. Danh sách "Không đồng bộ được" của spine không có bề mặt UX (UX dùng "N thay đổi cần xem lại").
- R31 — Enum trạng thái đính kèm của AD-19 thiếu `pending_move` mà AD-22 đưa vào. (spine:310, 352)
- R32 — Tham chiếu tới nhỏ không làm kẹt dev (story sau nhắc lại quy tắc): 2.1 thẻ Kỳ trên Home trước 3.1; 1.7 ghi vào `domain/money/` trước 3.1; 3.8 loại tài khoản đã xoá trước 3.16; 7.7 nhắc widget/Carry-over của Epic 8, 12. Màn S23 (3.6) không có story dựng khung riêng.

## Ghi chú về sprint-status

- Key story giữ dấu tiếng Việt (vd. `1-1-khung-app-flutter-chạy-được-trên-android-và-web`); script không có tuỳ chọn ASCII.
- Tách story (R4, R6) hoặc đổi thứ tự (R2) làm đổi key: sửa `epics.md` rồi chạy lại `bmad-sprint-planning`; script gộp, giữ trạng thái đã có và báo key mồ côi để đối soát.
