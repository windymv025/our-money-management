# Epic 5 Context: Quyền với dữ liệu và sẵn sàng lên Google Play

<!-- Generated from planning artifacts. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Cho người dùng thực hiện được quyền của mình với dữ liệu: mọi Thành viên (kể cả Người xem) xuất được dữ liệu sổ chung mình được xem ra Excel, CSV, JSON; Chủ hộ xoá được cả Hộ; Người dùng tự xoá tài khoản trong app hoặc qua một trang web công khai không cần cài app; rút lại đồng ý đi cùng luồng xoá; có trang chính sách bảo mật tối thiểu tiếng Việt. Đây là cổng phát hành bắt buộc của Google Play: chỉ khi epic này xong mới bật job CI đẩy app lên kênh thử nghiệm Google Play để gia đình cài. Phần xuất và xoá cho vùng Quỹ riêng được mở rộng ở Epic 6.

## Stories

- Story 5.1: Xuất Excel và CSV
- Story 5.2: Xuất JSON đầy đủ
- Story 5.3: Xoá Hộ
- Story 5.4: Xoá tài khoản trong app và rút lại đồng ý
- Story 5.5: Trang xoá tài khoản công khai và chính sách bảo mật tối thiểu
- Story 5.6: Sẵn sàng phát hành lên kênh thử nghiệm Google Play

## Requirements & Constraints

**Xuất dữ liệu**
- Mọi Vai trò đều xuất được, toàn bộ hoặc theo khoảng (Kỳ đang xem mặc định / Toàn bộ / Tuỳ chọn). Xuất Excel là Miễn phí.
- File chỉ chứa dữ liệu người xuất được xem. Chuyển khoản vào/ra Quỹ riêng của người khác ghi đúng chữ "Quỹ riêng", **không kèm tên** (quyết định này thắng câu "Quỹ riêng của <tên>" bên UX). Không ai, kể cả Chủ hộ, xuất được Quỹ riêng của người khác.
- Excel/CSV: tên cột theo Ngôn ngữ giao diện; nội dung gồm Giao dịch (kể cả Chuyển khoản, phí, số âm, điều chỉnh), Tài khoản tiền và cài đặt của chúng (loại kể cả Quỹ, nhóm, Tính vào tổng), Danh mục. Bộ cột Excel là bộ cột chuẩn mà file mẫu nhập (Epic 9) dùng lại, nên phải nhập lại được. Epic sau tự thêm dữ liệu của chúng (Trả góp, cài đặt thẻ ở Epic 7; Ghi chú theo ngày ở Epic 11).
- JSON: tên trường kỹ thuật cố định, không theo ngôn ngữ, kèm phiên bản định dạng (`schema_version`), mọi entity được xem với ID gốc. Phải có test đọc lại file vừa xuất ra đủ entity và đúng số dư (nền cho khôi phục từ file ở P2).
- Xuất từ dữ liệu trên máy, chạy được cả khi offline `[ASSUMPTION]`.

**Xoá**
- Xoá là xoá thật tài khoản đăng nhập và dữ liệu đi kèm, không phải vô hiệu hoá. Dữ liệu đang dùng xoá ngay; bản sao lưu máy chủ còn giữ tối đa 14 ngày. Không có trạng thái "đang chờ xoá".
- Người dùng tự hoàn tất, xác nhận hai bước, không phải liên hệ ai. Hai đường vào: trong app (≤ 3 chạm từ Home) và link web công khai.
- Xoá tài khoản: Giao dịch họ tạo trong Hộ còn người khác ở lại, Người tạo đổi thành "Thành viên cũ"; Hộ mà họ là Thành viên duy nhất bị xoá cùng; Quỹ riêng / vùng riêng của mọi membership bị xoá hẳn. Chủ hộ của Hộ còn người khác không bị chặn: chọn Chủ hộ mới, bỏ qua thì chuyển cho Người ghi vào Hộ sớm nhất, không có Người ghi thì cho Thành viên vào sớm nhất (không bao giờ là Thành viên trẻ em).
- Chủ hộ phải chuyển quyền trước khi rời; Hộ chỉ còn một người thì rời = xoá Hộ.
- Rút lại đồng ý xử lý dữ liệu cốt lõi = đi vào luồng xoá tài khoản. Rút lại Analytics / báo lỗi chỉ ghi một bản ghi đồng ý mới và tắt thu thập tương ứng.

**Pháp lý và phát hành**
- Trang chính sách bảo mật tối thiểu tiếng Việt (bản đầy đủ song ngữ là P2): dữ liệu nhạy cảm được xử lý, mục đích, nơi lưu (`asia-southeast1`), dữ liệu giữ lại và thời hạn (sao lưu ≤ 14 ngày), cách xoá tài khoản kèm link trang xoá. Thời hạn giữ bằng chứng đồng ý sau khi xoá tài khoản còn mở, phải chốt với người có chuyên môn pháp lý và ghi vào trang trước khi phát hành; không được tự bịa con số.
- Cổng phát hành: đồng ý + rút lại, chính sách tối thiểu, xuất, xoá trong app và qua web đều chạy trên `prod`; link trang xoá và link chính sách khai ở mục An toàn dữ liệu của Google Play; tên miền trùng developer website.
- Quy trình khôi phục sao lưu (restore sang database mới rồi đối soát) phải được tập dượt trên `dev` và ghi lại trước lần phát hành đầu. Mất dữ liệu tối đa 24 giờ khi khôi phục.

## Technical Decisions

- **File xuất tạo trên máy**, chỉ từ dữ liệu người đó đọc được (đọc từ `LedgerStore`, không query riêng). Code trong tính năng `import_export` ở mỗi lớp. Thư viện `.xlsx` chưa chọn: package `excel` không cập nhật từ 8/2024; chọn trong Story 5.1.
- **Command** (`deleteHousehold`, `deleteAccount`, `recordConsent` đã có từ Epic 1): Cloud Function callable TypeScript qua `defineCommand`, cần mạng (giao diện báo "Cần mạng"), mỗi lần chạy ghi một dòng `audit_log` không chứa số tiền / ghi chú. Không trigger Firestore nào chứa nghiệp vụ.
  - Cả hai Command xoá đòi `auth_time` ≤ 5 phút (đăng nhập lại nếu quá), chạy như **job tiếp tục được** nếu bị gián đoạn; document job chỉ máy chủ ghi.
  - Trước hết ghi xác ghi (`deleted_at` + `server_updated_at`) để máy khác thấy, rồi mới xoá cứng. `deleteHousehold` đặt `households/{hid}.deleted_at`, rồi xoá mọi dữ liệu Hộ kể cả mọi vùng `private/*`.
  - `deleteAccount`: đặt `users/{uid}.deleted_at` (Rules từ chối mọi lần ghi của `uid` này), thu hồi refresh token, đổi `members/{uid}.display_name` thành "Thành viên cũ" ở các Hộ còn người khác, chuyển quyền Chủ hộ, xoá Hộ chỉ có mình, xoá vùng riêng của mọi membership, xoá tài khoản Auth.
- **Rules**: "là Thành viên" gồm cả điều kiện Hộ chưa bị xoá; document job, `audit_log`, `consents` chỉ máy chủ ghi. Mỗi rule mới cần test trên Emulator.
- **Dọn máy** khi Hộ bị xoá hoặc xoá tài khoản: `terminate` + `clearPersistence` sau khi outbox các Hộ khác đã trống; dọn kho widget, huỷ nhắc cục bộ, xoá token push của thiết bị; không bao giờ âm thầm bỏ thay đổi chưa đồng bộ — outbox của Hộ bị mất được đưa cho người dùng "Xuất ra file" hoặc "Bỏ". Sau xoá tài khoản máy về S1.
- **Đồng ý**: mỗi mục đích một bản ghi trong `consents/{id}` qua `recordConsent`; rút lại là bản ghi mới (`accepted: false`), không sửa bản cũ.
- **Web công khai**: trang xoá tài khoản (S8) và trang chính sách host trên Cloudflare Workers Static Assets, cùng tên miền với bản web; đăng nhập Google trên web bằng popup.
- **Phát hành**: hai project `dev`/`prod` ở `asia-southeast1`; `prod` có sao lưu hằng ngày giữ 14 ngày và PITR 7 ngày. Job CI đẩy AAB bản `prod`, ký đúng, build `--obfuscate --split-debug-info`, lên kênh thử nghiệm; job chỉ chạy khi danh sách kiểm tra phát hành đã đánh dấu xong. Sửa `.github/` phải làm bằng tay (phiên tự động không được sửa workflow).
- Analytics, log, báo lỗi, `audit_log` không mang số tiền, ghi chú, tên Tài khoản tiền / Danh mục / Quỹ.

## UX & Interaction Patterns

- **S19 bottom-sheet "Xuất"**: điểm vào ở Báo cáo, menu ⋮ của Sổ, Cài đặt. Định dạng Excel (.xlsx) / CSV; JSON chỉ ở Cài đặt › Dữ liệu (cạnh Xuất Excel). Một nút chính nói rõ việc, ví dụ "Xuất CSV · 05/11 – 04/12/2026" → lưu về máy hoặc bảng chia sẻ hệ thống. Đang tạo: "Đang tạo file…" (tiến độ không xác định); lỗi: "Không tạo được file" + "Thử lại".
- Danh sách "Không đồng bộ được" và outbox của Hộ vừa rời có thêm "Xuất ra file" cạnh "Bỏ".
- **Xoá Hộ**: cuối S21 (Thành viên & Lời mời), chỉ Chủ hộ; hai bước, nêu số Thành viên và dữ liệu sẽ bị xoá. Hộ chỉ còn một người thì "Rời Hộ" hiện lại và dẫn vào đúng luồng này.
- **Hộ bị xoá khi đang mở** (mọi màn): lần đồng bộ kế tiếp hiện "Hộ <tên> đã bị xoá"; còn thay đổi chưa đồng bộ thì nêu số, cho "Xuất ra file" / "Bỏ"; sau xác nhận dọn dữ liệu Hộ khỏi máy, chuyển sang Hộ khác hoặc S3.
- **S37 xoá tài khoản**: Hộ › Cài đặt › Tài khoản › Xoá tài khoản (desktop ở Settings). Bước 1 nêu dữ liệu bị xoá, dữ liệu giữ lại và thời hạn, Hộ nào sẽ bị xoá, chọn Chủ hộ mới cho từng Hộ cần; bước 2 xác nhận lần cuối. Còn thay đổi chưa đồng bộ thì cảnh báo như hộp thoại đăng xuất S36.
- **Rút lại đồng ý** và link chính sách nằm ở Cài đặt › Giới thiệu & pháp lý. Link chính sách ở màn đồng ý S2 trỏ tới trang chính sách mới.
- **S8 trang xoá công khai**: một trang, không dùng khung điều hướng app; đăng nhập Google/email → cùng luồng hai bước như S37. Lỗi: sai đăng nhập; mất mạng ("Cần mạng" + Thử lại); "Tài khoản này đã được xoá". Bỏ trạng thái "đang chờ xoá" có trong bản UX cũ.
- Người xem không có nút ghi nhưng vẫn thấy và dùng được Xuất. Mọi chuỗi qua ARB (`vi`, `en`).

## Cross-Story Dependencies

- Dựa trên Epic 1 (đồng ý `recordConsent`, đăng xuất sạch máy, S36), Epic 2 (vòng đời Thành viên, chuyển quyền Chủ hộ, rời Hộ, S21), Epic 3 (`LedgerStore`, outbox và danh sách "Không đồng bộ được"), Epic 4 (Báo cáo, Sổ là điểm vào Xuất).
- 5.2 dùng chung quy tắc riêng tư và nguồn dữ liệu với 5.1. 5.4 dùng lại phần dọn máy / Hộ bị xoá của 5.3 (xoá Hộ chỉ có mình). 5.5 gọi cùng `deleteAccount` và luồng hai bước của 5.4. 5.6 cần 5.1–5.5 xong.
- Epic 6 mở rộng xuất và xoá cho vùng Quỹ riêng; Epic 7 và 11 thêm dữ liệu vào file xuất; Epic 9 dùng bộ cột Excel làm file mẫu nhập và dùng Xoá Hộ để dọn Hộ thử.
