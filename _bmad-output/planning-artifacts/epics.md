---
status: final
stepsCompleted: [1, 2, 3, 4]
scope: 'P1 chi tiết (story đầy đủ AC); FR P2/P3 chỉ liệt kê trong inventory, chưa chia story, trừ quảng cáo Gói Miễn phí (FR-35, Epic 17) và nguồn quyền lợi Gói, mã ưu đãi, trang quản trị (FR-69…FR-71, Epic 18), thêm 11/12/2026'
inputDocuments:
  - _bmad-output/planning-artifacts/prds/prd-our-money-management-2026-11-24/prd.md
  - _bmad-output/planning-artifacts/prds/prd-our-money-management-2026-11-24/addendum.md
  - _bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md
  - _bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md
  - _bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/EXPERIENCE.md
  - _bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/.working/gap-money-manager.md
  - docs/tong-quan-ky-thuat.md
---

# OurMoney - Epic Breakdown

## Overview

Tài liệu này chia OurMoney thành epic và story, lấy yêu cầu từ PRD, cặp spine UX (DESIGN.md + EXPERIENCE.md) và spine kiến trúc, để Developer agent làm được ngay.

**Phạm vi lần này:** chỉ P1, chia story chi tiết theo thứ tự build năm tầng đã chốt (PRD Q14). FR P2/P3 vẫn liệt kê trong inventory để giữ đường đi, nhưng chưa có story.

**Thứ tự ưu tiên khi các nguồn lệch nhau:** PRD (sản phẩm làm gì) → ARCHITECTURE-SPINE (thắng addendum và tong-quan-ky-thuat về kỹ thuật) → EXPERIENCE/DESIGN (thắng mockup). Với tính năng chung với Money Manager, chi tiết PRD chưa viết thì theo Money Manager.

## Requirements Inventory

### Functional Requirements

Quy ước chung của PRD (áp cho mọi FR dưới đây):
- FR không ghi giai đoạn = P1; `— P2`/`— P3` ở tiêu đề FR hoặc tiêu đề §4.x áp cho FR đó; "(từ P2)", "(từ P3)" = phần chỉ áp từ giai đoạn đó. `— Miễn phí` là nhãn giá (có ở mọi Gói), không phải giai đoạn.
- **Quy tắc Money Manager** (§0, chủ sản phẩm 25/11/2026): với tính năng chung, khi logic OurMoney khác Money Manager thì theo Money Manager. Thứ tự ưu tiên: (1) điều PRD ghi rõ thắng, kể cả "khác Money Manager có chủ đích" và danh sách "Không chép" ở addendum §11; (2) chi tiết PRD chưa viết của tính năng chung → theo Money Manager Android 4.13.3; (3) không áp cho phần riêng của OurMoney (Hộ, Vai trò, Quỹ riêng, Gói, Trợ lý AI) — nghi ngờ thì hỏi chủ sản phẩm. Chỗ áp ghi "(theo Money Manager)"; "MM" = Money Manager.
- Mọi khác biệt Gói (giới hạn, quảng cáo, Lượt AI) chỉ áp từ P3 (§5). P1–P2 không áp giới hạn Gói, không quảng cáo, chưa bán Gói.
- Thuật ngữ §3 dùng nguyên văn. Một số định nghĩa mang quy tắc (dev cần): Số dư luôn tính, không nhập tay; Người ghi tạm khoá không chiếm chỗ Người xem; Thành viên được ghi = Chủ hộ + Người ghi đang có quyền ghi; Người tạo ≠ Vai trò Người ghi; Lời mời có hạn dùng; Tài khoản tiền có tiền tệ, số dư ban đầu, thuộc một nhóm, có thể loại khỏi tổng; Chu kỳ sao kê ≠ Kỳ của Hộ; Giao dịch không có trường Quỹ (Quỹ = Tài khoản tiền của nó); Giao dịch đề xuất chưa nằm trong sổ tới khi xác nhận; Ngôn ngữ giao diện thuộc Người dùng, không thuộc Hộ; Người dùng có thể thuộc nhiều Hộ [ASSUMPTION].

FR-1 [P1] (F01) Đăng nhập: Người dùng đăng nhập được bằng Google hoặc email/mật khẩu; app iOS thêm Sign in with Apple (từ P3).
  - Một Người dùng đăng nhập nhiều thiết bị cùng lúc thấy cùng dữ liệu.
  - Đăng xuất xoá dữ liệu Hộ đã lưu trên thiết bị đó.
  - Nếu còn Giao dịch chưa đồng bộ: cảnh báo, nói rõ số Giao dịch chưa đồng bộ, cho chọn "đồng bộ xong rồi đăng xuất" hoặc "huỷ đăng xuất". Không bao giờ âm thầm xoá thay đổi chưa đồng bộ.
  - Lần đầu đăng nhập phải đồng ý xử lý dữ liệu (§7, CR-1).
  - Sign in with Apple chỉ có trên app iOS (NFR-3). Rủi ro: đọc chính sách store trước khi làm FR-1 (iOS).

FR-2 [P1] (F18) Khoá app: Người dùng bật được khoá app bằng PIN hoặc vân tay/Face ID và chọn sau bao lâu không dùng thì app hỏi lại.
  - Khi khoá bật, nội dung tài chính không hiện ở màn hình đa nhiệm của hệ điều hành.
  - Quên PIN → đăng nhập lại để đặt PIN mới; dữ liệu trên máy, kể cả Giao dịch chưa đồng bộ, giữ nguyên.
  - Trên bản web dùng PIN; sinh trắc học chỉ khi trình duyệt hỗ trợ (FR-21).
  - Liên quan: widget không hiện số tiền khi khoá bật (FR-22); thông báo Ngân sách không hiện số tiền trên màn khoá (FR-29).

FR-3 [P1] (F02) Tạo Hộ: Người dùng tạo được Hộ, trở thành Chủ hộ, chọn ngày bắt đầu Kỳ và Tiền chính của Hộ (mặc định VND, FR-11).
  - Hộ mới có sẵn bộ Danh mục mặc định theo ngôn ngữ của người tạo Hộ (FR-12, FR-44).
  - Người dùng thuộc nhiều Hộ chuyển qua lại được; mỗi lúc chỉ xem một Hộ. [ASSUMPTION]
  - Mọi dữ liệu tài chính thuộc đúng một Hộ; Hộ có 1 Chủ hộ và tại mỗi thời điểm ở một Gói (§3).

FR-4 [P1] (F02) Mời Thành viên: Chủ hộ tạo được Lời mời (link hoặc mã) với Vai trò định sẵn và gửi qua bất kỳ kênh nào.
  - Lời mời hết hạn sau 7 ngày hoặc khi đã dùng; Chủ hộ thu hồi được Lời mời chưa dùng. [ASSUMPTION]
  - (từ P3) Gói Miễn phí: tối đa 1 Người ghi đang có quyền ghi (ngoài Chủ hộ) và tối đa 1 Người xem — tổng 3 chỗ; không có Thành viên thứ 4. Lời mời đang chờ chiếm chỗ của Vai trò đó tới khi hết hạn hoặc bị thu hồi. Tạo Lời mời cho Vai trò đã đủ chỗ bị chặn và app giới thiệu Gói trả phí (FR-33).
  - (từ P3) Hộ đang có Người ghi tạm khoá hoặc đang vượt giới hạn Gói Miễn phí không tạo được Lời mời mới (FR-34).
  - Gói trả phí: số Thành viên và Vai trò không giới hạn.
  - (từ P2) Khi tạo Lời mời, Chủ hộ đánh dấu được người được mời là Thành viên trẻ em (FR-47).
  - UJ-1: Lời mời gửi qua Zalo, người nhận mở link trên iPhone → bản web mở ra, đăng nhập và thấy ngay dữ liệu Hộ.

FR-5 [P1] (F02) Phân quyền theo Vai trò: Hệ thống áp quyền theo bảng dưới, ở cả giao diện lẫn phía máy chủ.
  - Bảng quyền (Đọc sổ / Ghi Giao dịch / Quản lý Tài khoản tiền kể cả Quỹ chung, Danh mục / Tạo, sửa Quỹ riêng của mình / Mời, xoá Thành viên / Mua Gói trả phí):
    - Chủ hộ: Có / Có / Có / Có / Có / Có
    - Người ghi: Có / Có / Không / Có / Không / Có
    - Người ghi tạm khoá: Có / Không / Không / Không / Không / Có
    - Người xem: Có / Không / Không / Không / Không / Không
  - Thao tác vượt quyền bị từ chối ở máy chủ kể cả khi giao diện bị can thiệp.
  - Người ngoài Hộ không đọc được bất kỳ dữ liệu nào của Hộ.
  - "Đọc sổ" tuân theo quy tắc riêng tư Quỹ riêng (FR-13), cũng thực thi ở máy chủ.
  - [ASSUMPTION: Người ghi được tạo/sửa Danh mục? — mặc định Không, theo bảng]
  - [ASSUMPTION: Người ghi tạm khoá vẫn mua được Gói trả phí; mua xong thì Hộ có Gói và người đó có lại quyền ghi]
  - Q14: làm sớm (tầng 1) để Security Rules theo Vai trò đúng từ đầu.

FR-6 [P1] Quản lý vòng đời Thành viên: Chủ hộ đổi Vai trò, xoá Thành viên, chuyển quyền Chủ hộ cho Thành viên khác; Thành viên tự rời Hộ được.
  - (từ P3) Đổi Người xem thành Người ghi tuân theo cùng giới hạn Gói như FR-4.
  - Chủ hộ phải chuyển quyền trước khi rời Hộ; Hộ chỉ còn 1 người thì rời Hộ = xoá Hộ (FR-31).
  - Người mua Gói trả phí đang áp cho Hộ rời Hộ hoặc bị xoá → Hộ mất Gói ngay (FR-33, FR-34). App báo trước cho người mua khi rời Hộ, và cho Chủ hộ khi xoá Thành viên là người mua Gói.
  - Giao dịch do Thành viên đã rời/bị xoá tạo vẫn giữ nguyên và vẫn hiện tên Người tạo. [ASSUMPTION]
  - Quỹ riêng của Thành viên rời Hộ hoặc bị xoá khỏi Hộ bị **xoá hẳn**, không chuyển cho ai (AD-3, 26/11/2026):
    - Tên, Số dư, mọi Thu/Chi trong Quỹ đó bị xoá khỏi máy chủ; không ai (kể cả Chủ hộ, kể cả chính người đã rời) xem hay khôi phục được. Người rời muốn giữ thì xuất file trước (FR-31); màn xác nhận rời Hộ nhắc điều này.
    - Không ghi được Giao dịch mới vào/ra Quỹ đó.
    - Chuyển khoản nội bộ vào/ra Quỹ đó vẫn ở lại sổ, vẫn tính vào Số dư Tài khoản tiền phía bên kia; phía Quỹ hiện "Quỹ riêng" như mọi Quỹ riêng của người khác (FR-13).
    - Vào lại Hộ là một lần vào mới: Quỹ riêng cũ không quay lại.

FR-7 [P1] (F03) Quản lý Tài khoản tiền: Chủ hộ tạo, sửa, ẩn, xoá Tài khoản tiền loại tiền mặt, ngân hàng, thẻ ghi nợ, ví điện tử, Quỹ (FR-13), thẻ tín dụng (FR-9), các loại ở FR-10 và vàng (FR-66), với tiền tệ (FR-11) và số dư ban đầu. Quỹ riêng do chủ Quỹ tạo và quản lý (FR-5, FR-13). Cách tổ chức và xem Tài khoản tiền theo Money Manager.
  - Số dư = số dư ban đầu + Thu − Chi ± Chuyển khoản nội bộ (phí chuyển khoản là một khoản Chi, FR-14), theo tiền tệ của Tài khoản tiền đó.
  - **Thẻ ghi nợ:** gắn với một Tài khoản tiền ngân hàng (tài khoản liên kết), trừ tiền như tài khoản liên kết: Chi bằng thẻ ghi nợ làm giảm Số dư tài khoản liên kết; Giao dịch vẫn mang tên thẻ để lọc và xem. (Theo Money Manager.) [ASSUMPTION: cách thẻ ghi nợ trừ vào tài khoản liên kết — kiểm tra trên máy đang dùng MM]
  - **Nhóm:** mỗi Tài khoản tiền thuộc một nhóm (mặc định theo loại: Tiền mặt, Ngân hàng, Thẻ, Tiết kiệm…); Chủ hộ tạo, đổi tên nhóm, chuyển Tài khoản tiền giữa nhóm. Mỗi Người dùng thu gọn/mở rộng từng nhóm trên màn của mình. (Theo Money Manager.)
  - **Thứ tự:** Chủ hộ sắp xếp thứ tự Tài khoản tiền trong nhóm và thứ tự nhóm; mọi Thành viên thấy cùng thứ tự.
  - **Tính vào tổng:** tuỳ chọn mỗi Tài khoản tiền, mặc định bật. Tắt (ví dụ tiền gửi kỳ hạn) → Số dư không cộng vào tổng tài sản, tổng nợ, tài sản ròng (FR-10), nhưng Giao dịch vẫn hiện trong sổ và vẫn tính trong báo cáo Thu/Chi (FR-24, FR-25). (Theo Money Manager.)
  - **Ẩn:** không hiện khi ghi Giao dịch mới; Giao dịch cũ ở lại, báo cáo lịch sử vẫn đúng.
  - **Xoá và khôi phục:** Chủ hộ xoá được và khôi phục từ danh sách "Tài khoản tiền đã xoá". Xoá cần xác nhận, nói rõ số Giao dịch bị ảnh hưởng. [ASSUMPTION: như Money Manager, Thu/Chi của Tài khoản tiền đã xoá không hiện trong sổ và báo cáo cho tới khi khôi phục; khôi phục không giới hạn thời gian — kiểm tra trên máy đang dùng MM]
    - Chuyển khoản nội bộ giữa Tài khoản tiền bị xoá và Tài khoản tiền còn dùng (kể cả lần Trả thẻ tín dụng, FR-9) vẫn hiện ở phía còn dùng và vẫn tính vào Số dư của nó (Số dư các tài khoản khác không đổi khi xoá). Màn xác nhận xoá liệt kê các Tài khoản tiền khác có Chuyển khoản với tài khoản bị xoá. [ASSUMPTION: kiểm tra trên máy đang dùng MM]
  - **Chi tiết Tài khoản tiền:** mọi Thành viên xem một Tài khoản tiền theo ngày, tháng hoặc năm: Giao dịch, tổng tiền vào, tổng tiền ra, Số dư cuối mỗi khoảng — trừ Quỹ riêng của người khác (FR-13).

FR-8 [P1] Điều chỉnh số dư: Chủ hộ nhập số dư thực tế của một Tài khoản tiền; hệ thống tạo một Giao dịch điều chỉnh bằng chênh lệch. [ASSUMPTION: cần cho đối chiếu UJ-3; tương đương tính năng của Money Manager]
  - Giao dịch điều chỉnh được đánh dấu riêng và có thể loại khỏi báo cáo Thu/Chi.
  - Dùng để cập nhật giá trị bất động sản và tài khoản đầu tư (FR-10).

FR-9 [P1] (F22) Thẻ tín dụng: Chủ hộ khai báo cho thẻ tín dụng: Tài khoản tiền thanh toán, ngày chốt sao kê, ngày thanh toán. (Theo Money Manager.)
  - Thẻ hiện hai con số:
    - **Dư nợ** = tổng Chi trên thẻ chưa trả, gồm **đủ số tiền** các khoản Trả góp (FR-53) ngay từ ngày mua (= Số dư thẻ đổi dấu).
    - **Số phải trả** của chu kỳ sao kê đã chốt gần nhất = Chi trong chu kỳ đó **không tính khoản có Trả góp** + phần Trả góp đến hạn trong chu kỳ − phần đã trả. Mỗi khoản Chi chỉ vào số phải trả một lần (cả khoản hoặc từng phần Trả góp, không bao giờ cả hai). [ASSUMPTION: cách tính số phải trả khi có Trả góp — kiểm tra trên máy đang dùng MM]
    - Ví dụ chuẩn (dùng làm test): chốt ngày 20; 15/3 mua tủ lạnh 12.000.000đ trả góp 6 tháng + ăn tối 500.000đ cùng bằng thẻ → báo cáo Chi tháng 3 = 12.500.000đ; dư nợ 12.500.000đ; số phải trả chu kỳ chốt 20/3 = 500.000 + 2.000.000 = 2.500.000đ; Trả góp hiện đã trả 1/6, còn lại 10.000.000đ. Trả 2.500.000đ từ Tài khoản tiền thanh toán → dư nợ còn 10.000.000đ.
  - Khoản chi bằng thẻ là Chi tại thời điểm chi (báo cáo theo ngày chi), không phải lúc trả thẻ — kể cả Trả góp (ghi đủ số tiền vào ngày mua, FR-53).
  - Nút **Trả** tạo một Chuyển khoản nội bộ từ Tài khoản tiền thanh toán sang thẻ, số tiền điền sẵn = số phải trả, sửa được. Trả sớm trước ngày thanh toán, trả một phần, trả nhiều lần đều được; mỗi lần trả giảm dư nợ và số phải trả.
  - Ngày chốt/ngày thanh toán 29–31 mà tháng không có ngày đó → dùng ngày cuối tháng (cùng quy tắc FR-17).
  - Rủi ro §11: kiểm tra trên máy MM **trước bước kiến trúc** vì quyết định cách tính báo cáo.

FR-10 [P1] (F23) Vay nợ và tài sản: Chủ hộ tạo được Tài khoản tiền loại khoản vay, thấu chi, tiết kiệm, đầu tư, bảo hiểm, bất động sản, cho mượn/đi mượn; mọi Thành viên xem biểu đồ xu hướng tài sản ròng theo thời gian. (Theo Money Manager.)
  - **Thấu chi:** tài khoản ngân hàng được phép âm; Số dư âm là nợ. **Bất động sản:** tài sản như nhà, đất, xe; giá trị do Chủ hộ cập nhật bằng Giao dịch điều chỉnh (FR-8). [ASSUMPTION: hai loại này hành xử như nhóm Overdrafts và tài sản khác của Money Manager — kiểm tra trên máy đang dùng MM]
  - Tài sản ròng = tổng Số dư mọi Tài khoản tiền đang "Tính vào tổng" (FR-7); khoản vay, khoản đi mượn, thấu chi đang âm và dư nợ thẻ tín dụng tính là số âm. Biểu đồ có một điểm mỗi Kỳ, cùng đường tổng tài sản và tổng nợ. [ASSUMPTION]
  - Số dư bằng Tiền tệ phụ quy đổi về Tiền chính theo FR-11 (tỷ giá đã lưu của từng Giao dịch).
  - Tài sản ròng mỗi Thành viên thấy chỉ gồm Quỹ riêng của chính họ (FR-13) → có thể khác nhau giữa các Thành viên.
  - Tài khoản đầu tư chỉ ghi tiền bỏ vào, rút ra và giá trị do Chủ hộ cập nhật bằng Giao dịch điều chỉnh; không theo dõi giá thị trường hay danh mục đầu tư (§8).
  - Loại tiết kiệm, đầu tư, bảo hiểm, khoản vay có tuỳ chọn Chuyển khoản tính như Chi (FR-50).

FR-11 [P1] (F27, Miễn phí) Đa tiền tệ: Chủ hộ thêm Tiền tệ phụ và tạo Tài khoản tiền bằng Tiền tệ phụ; báo cáo quy đổi về Tiền chính. Có ở mọi Gói, từ P1 như Money Manager (đổi so với tài liệu kỹ thuật vốn xếp vào Premium).
  - Mọi số tiền lưu kèm mã tiền tệ. [ASSUMPTION: giải quyết mâu thuẫn "amount số nguyên VND" trong tài liệu kỹ thuật]
  - Tiền chính chọn lúc tạo Hộ (FR-3). [ASSUMPTION: không đổi được Tiền chính khi Hộ đã có Giao dịch]
  - Mỗi Tiền tệ phụ có một tỷ giá hiện hành trong cài đặt Hộ. Ghi Giao dịch bằng Tiền tệ phụ: điền sẵn tỷ giá hiện hành, người ghi sửa được cho riêng Giao dịch đó; Giao dịch giữ tỷ giá đã lưu, báo cáo quy đổi theo tỷ giá này. (Theo Money Manager — thay quy tắc cũ "tỷ giá của ngày Giao dịch".)
  - Chủ hộ cập nhật tất cả tỷ giá hiện hành cùng lúc, nhập tay hoặc áp giá thị trường lấy tự động (FR-68, AD-31); áp cho Giao dịch mới, không đổi Giao dịch cũ.
  - Vàng (FR-66, FR-67): mỗi Loại vàng là một tiền tệ của Hộ (đơn vị chỉ 2 chữ số, lượng 3, gram 2); mọi quy tắc FR-11 áp cho vàng, trừ định giá Số dư Tài khoản vàng và Quỹ riêng bằng vàng theo giá hiện hành.
  - Thu, Chi ghi bằng tiền tệ của Tài khoản tiền của nó. [ASSUMPTION: không ghi Thu/Chi bằng tiền tệ khác tiền tệ của Tài khoản tiền — kiểm tra trên máy đang dùng MM]
  - **Chuyển khoản nội bộ khác tiền tệ** (theo Money Manager): lưu số tiền nguồn (tiền tệ nguồn), tỷ giá, số tiền đích (tiền tệ đích). Tỷ giá điền sẵn từ tỷ giá hiện hành; sửa tỷ giá hoặc số tiền đích thì cái còn lại tự tính lại. Số dư mỗi bên đổi theo tiền tệ của nó. Phí (FR-14) tính theo tiền tệ nguồn.
  - **Tổng bằng Tiền chính** (theo Money Manager): báo cáo, Ngân sách, tổng Thu, Chi, Còn lại, tổng tài sản, tài sản ròng (FR-10, FR-24, FR-25, FR-26) quy đổi từng Giao dịch theo tỷ giá đã lưu của chính nó. Số dư ban đầu của Tài khoản tiền bằng Tiền tệ phụ quy đổi theo tỷ giá hiện hành lúc tạo Tài khoản tiền. [ASSUMPTION: tỷ giá cho số dư ban đầu]
  - **Chữ số thập phân:** theo chuẩn của tiền tệ (VND: 0; USD, EUR: 2). Ô nhập, máy tính trong ô số tiền (FR-16), mọi chỗ hiển thị dùng đúng số chữ số này; cách gõ dấu thập phân ở FR-45. [ASSUMPTION: theo chuẩn tiền tệ, Người dùng không tự chọn số chữ số như ở Money Manager]

FR-12 [P1] Danh mục: Chủ hộ tạo, sửa, ẩn, xoá, sắp xếp Danh mục Thu/Chi hai cấp (cha/con). Hộ mới có bộ Danh mục mặc định theo ngôn ngữ người tạo Hộ (FR-44).
  - Danh mục đã ẩn không hiện khi ghi Giao dịch mới; Giao dịch cũ vẫn giữ, vẫn hiện tên, vẫn tính trong báo cáo. [ASSUMPTION]
  - **Xoá Danh mục** (chủ sản phẩm 07/12/2026): sau xác nhận. Chưa có Giao dịch (Chủ hộ thấy) → xoá ngay. Có Giao dịch → chọn Danh mục khác cùng loại đang dùng để nhận, rồi xoá; mọi Giao dịch của Danh mục cũ tính dưới Danh mục nhận ở mọi nơi. Việc chuyển gồm cả Thu/Chi trong Quỹ riêng người khác (không lộ gì cho Chủ hộ), Mẫu, Định kỳ, phí chuyển khoản, Thùng rác, Giao dịch ghi offline rồi mới đồng bộ. Xoá cha xoá luôn con. Danh mục mặc định xoá được; Danh mục điều chỉnh số dư thì không. Ngân sách của Danh mục đã xoá bị bỏ. Chạy offline; chỉ có "Hoàn tác" ngay sau khi xoá. Không có mục Lịch sử sửa cho Giao dịch được chuyển. Cách Money Manager 4.13.3 xoá Danh mục chưa rõ [ASSUMPTION: kiểm tra trên máy đang dùng MM]; quyết định của chủ sản phẩm thắng. [ASSUMPTION: các điểm ngoài hai quyết định chính]
  - Chủ hộ bật/tắt Danh mục con (mặc định bật). Tắt → khi ghi chỉ chọn Danh mục cấp cha; Giao dịch cũ gắn Danh mục con giữ nguyên, báo cáo vẫn đúng. (Theo Money Manager.)
  - **Khác Money Manager có chủ đích:** bật/tắt Danh mục con là cài đặt của Hộ (MM: cài đặt của app trên từng máy), vì nhiều người cùng ghi một sổ.
  - Bộ mặc định có Danh mục Chi "Phí" dùng cho phí chuyển khoản (FR-14) [ASSUMPTION].

FR-13 [P1] (F04) Quỹ chung và Quỹ riêng: Quỹ là Tài khoản tiền loại Quỹ. Chủ hộ tạo, sửa, lưu trữ Quỹ chung; Chủ hộ và Người ghi tạo, sửa, lưu trữ Quỹ riêng của mình (FR-5). Thay mô hình "Quỹ là nhãn phân bổ gắn trên Giao dịch" (chủ sản phẩm 25/11/2026). Q14: Quỹ chung ở tầng 2, Quỹ riêng ở tầng 3.
  - **Tiền vào, ra Quỹ:** nạp = Chuyển khoản nội bộ từ Tài khoản tiền khác vào Quỹ; chi từ Quỹ = Chi có Tài khoản tiền là Quỹ; rút ra hay chuyển sang Quỹ khác = Chuyển khoản nội bộ ra khỏi Quỹ. Thu ghi thẳng vào Quỹ cũng được (ví dụ tiền mừng).
  - **Số dư Quỹ** tính như mọi Tài khoản tiền (FR-7). Quỹ có mọi tính năng Tài khoản tiền: tiền tệ, nhóm, thứ tự, Tính vào tổng, ẩn, xoá và khôi phục, chi tiết theo ngày/tháng/năm. [ASSUMPTION: Quỹ mới mặc định thuộc nhóm "Quỹ"]
  - Giao dịch **không có trường Quỹ**; báo cáo theo Quỹ = báo cáo theo Tài khoản tiền loại Quỹ (FR-24); lọc theo Quỹ = lọc theo Tài khoản tiền (FR-25).
  - **Lưu trữ Quỹ** = ẩn Tài khoản tiền (FR-7): không ghi được Giao dịch mới vào, ra hay trong Quỹ; Giao dịch cũ và báo cáo lịch sử giữ nguyên; Chủ hộ (Quỹ chung) hoặc chủ Quỹ (Quỹ riêng) bỏ lưu trữ được. [ASSUMPTION]
  - (từ P3) Gói Miễn phí: tạo Quỹ chung vượt giới hạn bị chặn, app giới thiệu Gói trả phí. Chỉ đếm Quỹ chung (Tài khoản tiền khác và Quỹ riêng không giới hạn); con số chỉnh từ xa (FR-36, Q3); Quỹ chung đã lưu trữ không tính. [ASSUMPTION]
  - (từ P3) Hộ về Gói Miễn phí (FR-34) mà vượt giới hạn Quỹ chung: không xoá Quỹ nào; các Quỹ chung vượt (tạo sau cùng) thành chỉ đọc tới khi có Gói trả phí lại hoặc Chủ hộ lưu trữ bớt. Quỹ chỉ đọc vẫn hiện Số dư, vẫn tính vào tổng; không ghi Thu, Chi hay Chuyển khoản vào, nhưng vẫn rút ra (Chuyển khoản ra) được; Giao dịch cũ vẫn sửa được. [ASSUMPTION]
  - **Riêng tư của Quỹ riêng — thực thi ở máy chủ, không chỉ ẩn giao diện:**
    - Chỉ chủ Quỹ thấy tên, Số dư, mọi Thu/Chi trong Quỹ riêng. Chủ hộ không có ngoại lệ (kể cả Quỹ riêng của vợ/chồng).
    - Người khác (kể cả Chủ hộ) chỉ thấy Chuyển khoản nội bộ vào/ra Quỹ riêng; phía Quỹ hiện "Quỹ riêng", không tên. Các Chuyển khoản này vẫn tính vào Số dư Tài khoản tiền phía bên kia.
    - Thu/Chi trong Quỹ riêng **ẩn hoàn toàn** với người khác: không có trong sổ, báo cáo, Ngân sách, tìm kiếm và lọc, file xuất, Lịch sử sửa, widget, nhắc và thông báo, dữ liệu gửi Trợ lý AI của họ. Số dư Quỹ riêng của người khác không cộng vào tổng tài sản, tài sản ròng họ xem (FR-10). [ASSUMPTION: Số dư Quỹ riêng không vào tổng của người khác]
    - **Báo cáo khác nhau theo người xem:** tổng Thu, Chi, Còn lại, thực chi so Ngân sách, tài sản ròng có thể khác giữa chủ Quỹ riêng và người khác; app ghi rõ trên báo cáo rằng con số không gồm Quỹ riêng của người khác. [ASSUMPTION: cách ghi chú trên báo cáo do UX chốt]
    - Chủ Quỹ ghi, sửa, xoá mọi Giao dịch có Quỹ riêng của mình. Thành viên được ghi khác ghi được Chuyển khoản **vào** Quỹ riêng của người khác (đích hiện "Quỹ riêng" của người đó, không thấy tên và Số dư), sửa/xoá Chuyển khoản do chính mình tạo; không ghi được Chuyển khoản ra hay Thu/Chi bên trong Quỹ riêng của người khác. (Chủ sản phẩm 25/11/2026; giải Q15.)
    - Mỗi Thành viên có Quỹ riêng chọn một **Quỹ nhận mặc định**. Người khác chỉ thấy một đích "Quỹ riêng của <tên>"; tiền chuyển vào đó vào Quỹ nhận mặc định; chủ Quỹ tự chuyển tiếp giữa các Quỹ riêng của mình.
    - Giao dịch định kỳ (FR-17) có Quỹ riêng chỉ do thiết bị chủ Quỹ sinh; Mẫu giao dịch (FR-16) dùng Quỹ riêng chỉ chủ Quỹ thấy. [ASSUMPTION]
    - Áp cho mọi nơi dữ liệu đi ra: sổ và mọi cách xem (FR-25), chi tiết Tài khoản tiền (FR-7), tài sản ròng (FR-10), danh sách lần lặp sắp tới (FR-17), Lịch sử sửa (FR-15), Mẫu và gợi ý ghi chú (FR-16), báo cáo kể cả xu hướng (FR-24, FR-27), Ngân sách (FR-26), Carry-over (FR-54), tìm kiếm và lọc (FR-25), sao chép và sửa hàng loạt (FR-51, FR-52), widget (FR-22), file xuất Excel/CSV/JSON/PDF (FR-27, FR-31), nhập Excel (FR-57), dữ liệu gửi Trợ lý AI (FR-41, CR-9), thông báo đẩy và nhắc (FR-28, FR-29, FR-56).
  - Quỹ riêng của Thành viên rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản bị xoá hẳn (FR-6, FR-31).

FR-14 [P1] (F05) Ghi Giao dịch: Chủ hộ và Người ghi tạo, sửa, xoá Giao dịch Thu, Chi, Chuyển khoản nội bộ.
  - **Thu, Chi:** số tiền, ngày giờ, Tài khoản tiền (có thể là Quỹ), Danh mục, ghi chú, Tag, ảnh (FR-19).
  - **Số tiền âm:** Thu hoặc Chi được phép âm (hoàn tiền, cashback, người khác trả lại phần của họ), vào cùng Danh mục với khoản gốc. Báo cáo, Ngân sách, mọi tổng trừ thẳng (Chi −25.000đ giảm tổng Chi của Danh mục đó). (Theo Money Manager.)
  - **Chuyển khoản nội bộ** là **một** bản ghi: Tài khoản tiền nguồn, đích, số tiền, phí (tuỳ chọn), ghi chú, Tag, ngày giờ; **không có Danh mục**. Nạp/rút Quỹ và chuyển giữa các Quỹ đều là Chuyển khoản. Đổi chiều nguồn ⇄ đích bằng một chạm. (Theo Money Manager.)
  - Chuyển khoản khác tiền tệ: thêm tỷ giá và số tiền đích (FR-11).
  - "Chuyển khoản không có Danh mục" áp mọi nơi: Mẫu Chuyển khoản (FR-16); Chuyển khoản không tách được (FR-18); Giao dịch đề xuất Chuyển khoản (FR-37, FR-41); dòng Chuyển khoản trong file nhập bỏ qua cột Danh mục (FR-30, FR-57).
  - Chuyển khoản không vào tổng Thu hay Chi, trừ ngoại lệ FR-50.
  - **Phí chuyển khoản:** một khoản Chi từ Tài khoản tiền nguồn, bằng tiền tệ nguồn, gắn với Chuyển khoản: nguồn giảm số tiền + phí, đích tăng đúng số tiền. Phí là Chi của nguồn, kể cả khi nguồn là Quỹ. Sửa/xoá Chuyển khoản thì phí đi theo. (Theo Money Manager.) [ASSUMPTION: khoản phí vào Danh mục Chi "Phí" có sẵn trong bộ mặc định, đổi được]
  - Mỗi Giao dịch lưu Người tạo và người sửa cuối.
  - Xoá Giao dịch là xoá mềm, khôi phục được trong 30 ngày. [ASSUMPTION: thời hạn]

FR-15 [P1] Lịch sử sửa: Mọi Thành viên xem được Lịch sử sửa của Giao dịch mình được xem: ai sửa, lúc nào, giá trị trước và sau. Người khác không thấy Lịch sử sửa của Thu/Chi trong Quỹ riêng; phía Quỹ riêng của Chuyển khoản hiện "Quỹ riêng" ở mọi phiên bản (FR-13). [ASSUMPTION: Lịch sử sửa là tính năng mới, tài liệu kỹ thuật chưa có]
  - Hai Thành viên sửa cùng Giao dịch lúc mất mạng: bản có thời điểm sửa trên thiết bị muộn hơn được giữ, bản kia nằm trong Lịch sử sửa; không bản sửa nào mất hẳn (UJ-2).
  - Xung đột giải quyết theo cả Giao dịch, không ghép từng trường.
  - Xoá thắng sửa, bất kể thời điểm sửa; Giao dịch bị xoá vẫn khôi phục được (FR-14).
  - Thiết bị có đồng hồ nhanh hơn giờ máy chủ quá 5 phút: không lưu được bản sửa lên máy chủ, báo "Kiểm tra giờ trên máy"; bản sửa vẫn nằm trên máy tới khi chỉnh giờ. (AD-12, 26/11/2026.) [ASSUMPTION: ngưỡng 5 phút]

FR-16 [P1] (F17) Nhập nhanh: Chủ hộ và Người ghi tạo Mẫu giao dịch và ghi từ Mẫu bằng một chạm; ô số tiền tự tính phép tính (`+ − × ÷`), giữ phần thập phân theo tiền tệ của Tài khoản tiền (FR-11).
  - Mẫu Thu, Chi điền sẵn Danh mục, Tài khoản tiền (kể cả Quỹ), tuỳ chọn số tiền, ghi chú, Tag; không có trường Quỹ. Mẫu Chuyển khoản điền nguồn và đích, không Danh mục. [ASSUMPTION: các trường của Mẫu]
  - Từ lúc mở app (đã mở khoá) tới lúc lưu Giao dịch từ Mẫu ≤ 3 thao tác. [ASSUMPTION: mục tiêu UX] Áp cho cả app Android lẫn bản web trên trình duyệt điện thoại (FR-21), từ P1.
  - **Tự hoàn thành ghi chú:** gõ ghi chú → gợi ý ghi chú đã dùng; chọn thì điền. Người dùng xoá (đặt lại) lịch sử gợi ý trong cài đặt. (Theo Money Manager.) [ASSUMPTION: gợi ý lấy từ ghi chú của các Giao dịch người dùng được xem trong Hộ; đặt lại chỉ áp cho người đó]
  - UJ-2: phím `000` giúp gõ nhanh; ô hiểu theo đồng; `350000+42000` tự cộng hiện 392.000 ₫.
  - Mẫu dùng Quỹ riêng chỉ chủ Quỹ thấy (FR-13).

FR-17 [P1] (F16) Giao dịch định kỳ: Chủ hộ và Người ghi tạo Giao dịch định kỳ Thu, Chi, Chuyển khoản nội bộ lặp **mỗi N ngày, tuần, tháng hoặc năm** (ví dụ mỗi 2 tuần, mỗi 3 tháng); sửa hoặc bỏ qua một lần mà không đổi cả chuỗi. (Theo Money Manager.)
  - Mỗi Giao dịch định kỳ chọn cách lần lặp kế tiếp hiện trong sổ: **vào đúng ngày**, hoặc **từ ngày đầu Kỳ** chứa ngày đó (FR-23; hiện trước như Giao dịch có ngày tương lai). [ASSUMPTION: "đầu tháng" của Money Manager là đầu Kỳ của Hộ; lần lặp hiện trước tính vào Số dư và báo cáo theo ngày của nó — kiểm tra trên máy đang dùng MM]
  - Lần lặp hằng tháng/hằng năm vào ngày 29–31 mà tháng không có → ngày cuối tháng; áp cả cho ngày chốt/ngày thanh toán thẻ (FR-9). [ASSUMPTION]
  - Thành viên xem danh sách lần lặp sắp tới của mọi Giao dịch định kỳ mình được xem, sắp theo ngày; Quỹ riêng của người khác theo FR-13.
  - Một lần lặp chỉ sinh đúng một Giao dịch dù nhiều thiết bị cùng mở app.
  - Lần lặp đến hạn khi mọi thiết bị mất mạng: sinh khi thiết bị đầu tiên có mạng lại, với ngày giờ đúng của lần lặp.
  - Chỉ thiết bị của Thành viên được ghi sinh lần lặp, khi app được mở lúc có mạng; thiết bị Người xem không sinh. [ASSUMPTION] Định kỳ có Quỹ riêng chỉ thiết bị chủ Quỹ sinh (FR-13).
  - UJ-5: bỏ qua riêng lần tháng 6 → báo cáo tháng 6 không có khoản đó, tháng 7 tự xuất hiện lại.

FR-18 [P2] (F21) Tách Giao dịch: Chủ hộ và Người ghi tách một Giao dịch Thu hoặc Chi thành nhiều Dòng tách, mỗi dòng một Danh mục; mọi Dòng tách dùng chung Tài khoản tiền (kể cả Quỹ); Chuyển khoản không tách được (FR-14).
  - Tổng Dòng tách phải bằng số tiền Giao dịch; lệch thì không cho lưu.
  - Báo cáo theo Danh mục và Ngân sách tính theo từng Dòng tách.

FR-19 [P1] (F25) Ảnh hoá đơn: Chủ hộ và Người ghi đính kèm **nhiều ảnh** vào một Giao dịch (chụp mới hoặc chọn từ máy); mọi Thành viên xem và lưu ảnh về máy. (Theo Money Manager.)
  - Ảnh được nén trước khi tải lên.
  - Ảnh đính kèm lúc mất mạng được tải lên khi có mạng lại (FR-20). [ASSUMPTION]
  - (từ P3) Gói Miễn phí có giới hạn dung lượng ảnh mỗi Hộ (Q3). [ASSUMPTION: giới hạn dung lượng ảnh vẫn thuộc khác biệt Gói như tài liệu gốc]
  - Bản sao Giao dịch không chép ảnh (FR-51).

FR-20 [P1] (F06) Ghi offline và đồng bộ: Mọi Thành viên xem sổ khi mất mạng; Thành viên được ghi tạo, sửa Giao dịch khi mất mạng; thay đổi tự đồng bộ khi có mạng lại.
  - Mỗi Giao dịch chưa đồng bộ có dấu hiệu nhìn thấy; dấu biến mất khi đã đồng bộ.
  - Khi các thiết bị đều có mạng, thay đổi hiện trên máy kia trong thời gian NFR-2 (≤ 5 giây ở 95%).
  - Liên quan NFR-1 (không mất dữ liệu khi app bị tắt trước lúc đồng bộ), FR-15 (xung đột), FR-1 (đăng xuất khi chưa đồng bộ).

FR-21 [P1] (F09) Bản web: Thành viên dùng toàn bộ tính năng của sổ trên trình duyệt (máy tính và điện thoại) và cài được như PWA.
  - Chạy độc lập: không cần điện thoại mở app hay cùng Wi-Fi, không khoá app mobile khi dùng (khác PC Manager của Money Manager).
  - Trên máy tính: bố cục tận dụng màn rộng cho đối chiếu: danh sách Giao dịch dạng bảng, lọc nhiều điều kiện cùng lúc (FR-25). (UJ-3)
  - **Từ P1**, trên trình duyệt điện thoại (kể cả Safari iPhone): bố cục một cột vừa màn hình; ghi nhanh từ Mẫu đạt cùng mục tiêu số thao tác như app Android (FR-16). Đây là cách người dùng iPhone ghi sổ ở P1–P2, với mọi tính năng ngang bằng Money Manager của §9.1 trừ widget; nhắc ghi sổ chỉ ở mức cố gắng (FR-56).
  - Bản web ghi được khi mất mạng (FR-20) sau khi đã mở ít nhất một lần lúc có mạng. [ASSUMPTION]
  - Khoá app (FR-2) dùng PIN; sinh trắc học chỉ khi trình duyệt hỗ trợ. Tới khi có app iOS: không có widget (FR-22); thông báo đẩy và nhắc ghi sổ (FR-56) chỉ mức cố gắng; giới hạn cụ thể ở addendum §10. [ASSUMPTION]
  - Bản web không có quảng cáo (FR-35).
  - Dùng chung Ngôn ngữ giao diện với app (FR-43). Là đường vào xoá tài khoản qua link công khai (FR-31).

FR-22 [P1 Android; P3 iOS] (F26) Widget: Người dùng đặt widget trên màn hình chính Android để ghi nhanh và xem tổng thu chi Kỳ hiện tại. (Theo Money Manager.)
  - **Widget ghi nhanh:** nút Thu, Chi, Chuyển khoản nội bộ mở thẳng form ghi; tuỳ chọn hiện các Mẫu giao dịch (FR-16) để ghi một chạm. [ASSUMPTION: các kiểu widget cụ thể do UX chốt theo 3 kiểu widget của Money Manager]
  - **Widget tổng:** Thu, Chi, Còn lại của Kỳ hiện tại, cùng quy tắc tổng FR-25 (gồm ngoại lệ FR-50) và theo quyền xem (FR-13).
  - Chỉnh được độ trong suốt widget (Q14 tầng 5).
  - Theo quyền Vai trò: Người xem và Người ghi tạm khoá không thấy nút ghi. [ASSUMPTION]
  - Khoá app (FR-2) bật → widget không hiện số tiền; nút ghi mở form chỉ sau khi mở khoá. [ASSUMPTION]
  - Theo riêng tư Quỹ riêng (FR-13): không hiện Quỹ riêng hay Thu/Chi trong Quỹ riêng của người khác.
  - Không có widget trên bản web (addendum §10). Widget iOS từ P3.
  - **Lối tắt ghi nhanh** (chủ sản phẩm 07/12/2026), chỉ mở form ghi (S11), không ghi thẳng: thông báo ghi nhanh trên thanh thông báo Android (nút Chi, Thu, Chuyển khoản; bật/tắt trong Cài đặt, mặc định tắt [ASSUMPTION]); ô Cài đặt nhanh "Ghi Chi" (Android); lối tắt khi nhấn giữ biểu tượng app (Android: Ghi Chi, Ghi Thu, Chuyển khoản; bản web đã cài trên Android Chrome: Ghi Chi, Ghi Thu; iPhone không có). Theo Vai trò và khoá app như widget; không chứa số tiền hay tên. Money Manager 4.13.3 có ghi nhanh từ thanh thông báo hay không: chưa rõ [ASSUMPTION: kiểm tra trên máy đang dùng MM].

FR-23 [P1] (F20) Kỳ tuỳ chỉnh: Chủ hộ chọn ngày bắt đầu Kỳ (1–28) và ngày đầu tuần; mọi báo cáo và Ngân sách tính theo Kỳ; mọi báo cáo và cách xem theo tuần (FR-24, FR-25) tính theo ngày đầu tuần này.
  - Ngày đầu tuần là cài đặt như Money Manager (thay quy tắc cũ "theo Ngôn ngữ giao diện" ở FR-45). [ASSUMPTION: mặc định Thứ Hai] Mặc định ngày bắt đầu Kỳ: ngày 1 (§3).
  - **Khác Money Manager có chủ đích:** ngày đầu tuần (và ngày bắt đầu Kỳ) là cài đặt của Hộ, không theo từng máy, để tổng theo tuần giống nhau giữa vợ và chồng.
  - Đổi ngày bắt đầu Kỳ có hiệu lực ngay cho báo cáo và Ngân sách: mọi Kỳ (kể cả Kỳ hiện tại) tính lại theo ranh giới mới; Ngân sách theo Danh mục giữ hạn mức đã đặt mỗi Kỳ, chỉ đổi ranh giới. [ASSUMPTION: như Money Manager, nơi ngày bắt đầu tháng là cài đặt hiển thị — kiểm tra trên máy đang dùng MM]

FR-24 [P1] (F07) Báo cáo cơ bản: Thành viên xem Thu, Chi, chênh lệch theo Kỳ, theo Danh mục, theo Tài khoản tiền, theo Quỹ (Tài khoản tiền loại Quỹ), theo Người tạo.
  - **Loại khoảng thời gian:** tuần (theo ngày đầu tuần, FR-23), tháng (theo Kỳ), năm, hoặc khoảng tuỳ chọn. (Theo Money Manager.)
  - **Xu hướng nhiều khoảng** (Miễn phí, theo Money Manager; chuyển từ FR-27; Q14 tầng 4): biểu đồ Thu, Chi qua nhiều khoảng liên tiếp; chạm một Danh mục để xem xu hướng riêng Danh mục đó. Bảng so sánh mọi Danh mục qua nhiều Kỳ cạnh nhau thuộc FR-27 (P3).
  - Chuyển khoản không vào tổng Thu/Chi, trừ FR-50. Phí chuyển khoản tính là Chi (FR-14). Số tiền âm trừ thẳng vào Danh mục của nó.
  - Giao dịch của Tài khoản tiền đã tắt "Tính vào tổng" vẫn được tính (FR-7).
  - Mọi tổng bằng Tiền chính, quy đổi theo tỷ giá đã lưu từng Giao dịch (FR-11).
  - **Theo Tài khoản tiền và theo Quỹ:** mỗi khoản Chi thuộc đúng một Tài khoản tiền, kể cả phí chuyển khoản và Chuyển khoản tính như Chi (thuộc nguồn) → tổng các dòng = tổng Chi của báo cáo. Báo cáo theo Quỹ chỉ gồm Tài khoản tiền loại Quỹ: Thu, Chi từng Quỹ, và tiền nạp vào, rút ra (Chuyển khoản, không tính Thu/Chi). [ASSUMPTION: báo cáo theo Quỹ hiện cả tiền nạp, rút]
  - Mỗi người xem chỉ thấy Quỹ riêng của chính mình → báo cáo khác nhau theo người xem (FR-13).
  - Giao dịch điều chỉnh có thể loại khỏi báo cáo Thu/Chi (FR-8). Dòng Carry-over không tính vào báo cáo (FR-54).

FR-25 [P1] (F19) Xem sổ, tìm kiếm và hiển thị: Thành viên xem sổ theo nhiều cách, tìm theo ghi chú, lọc theo Tài khoản tiền (một/nhiều, hoặc theo loại — ví dụ mọi Quỹ), Danh mục, Người tạo, Tag, khoảng thời gian; chọn giao diện sáng/tối. (Cách xem sổ theo Money Manager.)
  - Các cách xem:
    - **Ngày** — Giao dịch nhóm theo ngày, Thu, Chi mỗi ngày.
    - **Lịch** — lịch tháng có Thu, Chi, Còn lại từng ngày.
    - **Tuần** — tổng Thu, Chi, Còn lại từng tuần trong Kỳ (tuần theo FR-23); tuần đầu/cuối Kỳ có thể < 7 ngày vì cắt ở ranh giới Kỳ. [ASSUMPTION: kiểm tra trên máy đang dùng MM]
    - **Tháng** — tổng Thu, Chi, Còn lại từng Kỳ trong năm (mỗi "tháng" là một Kỳ), để so các tháng (Miễn phí).
    - **Tổng kết** — Thu, Chi, Còn lại của Kỳ, chi theo Tài khoản tiền, tình hình Ngân sách (FR-26).
  - Mỗi cách xem hiện tổng Thu, Chi, Còn lại của khoảng đang xem; Chuyển khoản không tính, trừ FR-50; bằng Tiền chính (FR-11), theo quyền xem (FR-13).
  - Ghi chú theo ngày (FR-55) hiện ở Ngày và Lịch; dòng Carry-over (FR-54) hiện khi Hộ bật.
  - Mỗi Người dùng chọn màn mở đầu: Ngày hoặc Lịch. [ASSUMPTION: theo từng Người dùng] (Q14 tầng 5)
  - Mỗi Người dùng đổi màu hiển thị Thu và Chi (mặc định theo thiết kế). (Theo Money Manager.) [ASSUMPTION: theo từng Người dùng] (Q14 tầng 5)
  - Mỗi Người dùng chọn kiểu màu icon Danh mục: theo Danh mục (mặc định), theo loại Giao dịch, đơn sắc; đồng bộ giữa các thiết bị của người đó, không đổi màn của Thành viên khác. (Chủ sản phẩm 10/12/2026; không có trong Money Manager.)
  - Tìm theo ghi chú cũng tìm trong Ghi chú theo ngày.
  - Lọc nhiều điều kiện lấy Giao dịch thoả tất cả (giao); danh sách kết quả hiện tổng Thu và tổng Chi (cùng quy tắc Chuyển khoản), và chọn được tất cả kết quả để sửa hàng loạt (FR-52). [ASSUMPTION]
  - Tìm kiếm/lọc không trả về Thu/Chi trong Quỹ riêng của người khác, không lọc được theo Quỹ riêng của người khác.

FR-26 [P1] (F24, Miễn phí) Ngân sách cơ bản: Chủ hộ đặt Ngân sách theo Danh mục cho mỗi Kỳ; mọi Thành viên xem biểu đồ Ngân sách so với thực chi. Có từ P1, như Money Manager.
  - Thực chi theo quy tắc báo cáo FR-24: số tiền âm trừ thẳng; quy đổi Tiền chính theo tỷ giá đã lưu (FR-11); theo quyền xem → không gồm Chi trong Quỹ riêng của người khác (FR-13).
  - Ngân sách Kỳ trước được sao làm mặc định cho Kỳ mới; phần dư/vượt không chuyển sang Kỳ sau (Chuyển Ngân sách dư/vượt thuộc FR-27; khác Carry-over FR-54). [ASSUMPTION]
  - Chuyển khoản tính như Chi không vào Ngân sách theo Danh mục (FR-50) [ASSUMPTION]. Dòng tách tính theo từng dòng (FR-18, P2).

FR-27 [P3] (F14) Báo cáo nâng cao: Thành viên so sánh chi tiết các Kỳ theo từng Danh mục và xuất báo cáo PDF; Chủ hộ dùng Ngân sách nâng cao (Chuyển Ngân sách dư/vượt, Ngân sách theo Quỹ, so sánh Ngân sách nhiều Kỳ — §3, [ASSUMPTION: nội dung — Q4]).
  - So sánh chi tiết: một bảng đặt mọi Danh mục qua N Kỳ cạnh nhau, có chênh lệch số tiền và phần trăm. Khác xu hướng một Danh mục ở FR-24. [ASSUMPTION: nội dung so sánh — Q4]
  - Xu hướng nhiều khoảng (FR-24), cách xem Tháng (FR-25), xuất Excel (FR-31) là Miễn phí, đã chuyển khỏi FR-27.
  - File PDF chỉ chứa dữ liệu người xuất được xem (FR-13).
  - [ASSUMPTION: thuộc Gói trả phí như tài liệu gốc — chờ xác nhận, Q4]

FR-28 [P2] Nhắc Giao dịch định kỳ: Thành viên nhận thông báo đẩy trước ngày đến hạn của Giao dịch định kỳ (mặc định trước 1 ngày, tắt được).
  - [ASSUMPTION: tính năng mới, tài liệu kỹ thuật chưa định nghĩa thông báo]. Theo Ngôn ngữ giao diện (FR-43); theo riêng tư FR-13.

FR-29 [P2] Cảnh báo Ngân sách: Chủ hộ và Người ghi nhận thông báo khi số đã chi của một Danh mục đạt 80% và 100% Ngân sách (tắt được). Số đã chi theo quyền xem của người nhận (FR-13, FR-26).
  - Không hiện số tiền trên màn hình khoá nếu khoá app (FR-2) bật.

FR-30 [P1] (F15) Nhập từ Money Manager: Chủ hộ nhập dữ liệu Money Manager (Realbyte) từ file xuất Excel hoặc từ file sao lưu `.mmbak` (thêm 11/12/2026): Tài khoản tiền, Danh mục, Giao dịch.
  - Trước khi ghi: bản xem trước, số dòng hợp lệ, từng dòng lỗi kèm lý do.
  - Danh mục/Tài khoản tiền chưa có → đề xuất tạo mới hoặc ánh xạ vào cái có sẵn. Một tài khoản MM ánh xạ được thành Quỹ chung. [ASSUMPTION]
  - Nhập lại cùng file không tạo Giao dịch trùng. [ASSUMPTION]
  - **Được nhập** (theo file xuất thật, 06/12/2026; `docs/money-manager-export-format.md`): file chỉ có một bảng Giao dịch. Nhập được tên Tài khoản tiền, Danh mục và Danh mục con đã dùng, Thu, Chi, Chuyển khoản (mỗi Chuyển khoản là **một** dòng, Tài khoản tiền đích ở cột Danh mục; bỏ qua Danh mục, FR-14), điều chỉnh số dư (`Modified Bal.` → Giao dịch điều chỉnh, FR-8), ghi chú, ngày giờ, tiền tệ và số tiền theo Tiền chính (suy ra tỷ giá, FR-11). File không có thông tin Tài khoản tiền (loại, nhóm, số dư ban đầu, Tính vào tổng), phí Chuyển khoản, số âm hay dấu Trả góp: xem trước cho Chủ hộ khai loại, nhóm, tiền tệ từng Tài khoản tiền và nhập Số dư đang thấy ở Money Manager để tính số dư ban đầu; phí cũ và khoản Chi trả góp vào sổ đúng như đã ghi (khoản Chi thường). [ASSUMPTION: cách khai Tài khoản tiền và số dư ban đầu trong xem trước]
  - **Không nhập được, khai lại bằng tay:** cài đặt thẻ tín dụng (Tài khoản tiền thanh toán, ngày chốt, ngày thanh toán), Tính vào tổng, Chuyển khoản tính như Chi, kế hoạch Trả góp đang chạy (n và số phần đã trả), Giao dịch định kỳ, Ngân sách, Ghi chú theo ngày, ảnh, Mẫu giao dịch. Sau khi nhập, app hiện danh sách việc cần khai lại. [ASSUMPTION: file xuất của Money Manager không chứa các phần này]
  - **Nguồn file sao lưu `.mmbak`** (thêm 11/12/2026; `docs/money-manager-backup-format.md`): SQLite đọc chỉ-đọc trên máy. Nhập thêm được: Tiền tệ phụ và tỷ giá, tiền tệ tự tạo không mã ISO (trước Epic 16: để lại hoặc nhập theo giá trị Tiền chính; sau Epic 16: Loại vàng), nhóm và thứ tự, loại Tài khoản tiền theo nhóm, Ẩn, Chuyển khoản tính như Chi, cài đặt thẻ tín dụng và thẻ ghi nợ, cả cây Danh mục (kể cả chưa dùng; đã xoá mà còn Giao dịch → ẩn), Chuyển khoản từ cặp dòng (giữ hai số tiền khi khác tiền tệ), phí (`fee_of`), điều chỉnh số dư, Tag; số dư ban đầu 0 vì Số dư Money Manager là tổng các dòng; cài đặt Hộ đề xuất, không tự áp; ID theo uid của Money Manager. Danh sách khai lại ngắn lại. [ASSUMPTION: nghĩa một số cột, xem Open questions của tài liệu định dạng]
  - UJ-1: ngoại lệ Danh mục không khớp → đề xuất tạo mới hoặc gộp vào Danh mục có sẵn trước khi ghi.
  - Q14: làm ở tầng 3, sau khi đã có mọi loại Tài khoản tiền; file xuất mẫu thật đã có (06/12/2026, chỉ trên máy dev).

FR-31 [P1] (F08 + pháp lý + Google Play) Xuất dữ liệu và xoá tài khoản: Mọi Thành viên xuất được dữ liệu Hộ mình được xem (FR-13), toàn bộ hoặc một khoảng thời gian, ra Excel, CSV hoặc JSON (Excel Miễn phí, chuyển từ FR-27). Người dùng tự xoá được tài khoản và dữ liệu đi kèm; Chủ hộ xoá được cả Hộ. Xoá tài khoản là điều kiện bắt buộc lên Google Play (CR-10), có từ bản đầu tiên qua Google Play. [ASSUMPTION: chọn khoảng thời gian khi xuất; mọi Thành viên, kể cả Người xem, đều xuất được như ở Money Manager]
  - **Xuất:**
    - Mọi định dạng theo riêng tư Quỹ riêng: chỉ chứa Quỹ riêng của chính người xuất; Chuyển khoản vào/ra Quỹ riêng của người khác ghi "Quỹ riêng". Không ai, kể cả Chủ hộ, xuất được Quỹ riêng của người khác.
    - Excel, CSV dùng tên cột theo Ngôn ngữ giao diện (FR-43); Excel dùng cùng bộ cột với file mẫu nhập (FR-57).
    - JSON dùng tên trường kỹ thuật cố định, không theo ngôn ngữ, kèm phiên bản định dạng, để khôi phục được (FR-49) dù khác ngôn ngữ.
    - File xuất gồm cả Ghi chú theo ngày (FR-55), Trả góp (FR-53), cài đặt Tài khoản tiền (loại kể cả Quỹ; nhóm; Tính vào tổng; Chuyển khoản tính như Chi; cài đặt thẻ). [ASSUMPTION]
  - **Xoá tài khoản:**
    - Hai đường vào: (1) trong app, Cài đặt → Tài khoản, ≤ 3 lần chạm từ màn hình chính; (2) trên bản web qua link công khai không cần cài app (người đã gỡ app vẫn đăng nhập và xoá được). Link khai báo trong mục An toàn dữ liệu (Data safety) Google Play.
    - Người dùng tự hoàn tất, không phải gửi email/liên hệ hỗ trợ. Xác nhận hai bước.
    - Xoá thật tài khoản đăng nhập và dữ liệu cá nhân, không chỉ vô hiệu hoá/tạm khoá. Dữ liệu đang dùng bị xoá ngay khi hoàn tất; bản sao lưu máy chủ giữ dữ liệu đã xoá tối đa 14 ngày (AD-16, giải Q7). Chính sách bảo mật công bố đúng thời hạn này.
    - Dữ liệu giữ lại sau khi xoá (nghĩa vụ pháp lý hoặc thuộc Hộ còn Thành viên khác) và thời hạn giữ nêu rõ trên màn xác nhận và trong chính sách bảo mật.
    - Người bị xoá không còn trong Hộ nào; Giao dịch họ tạo trong Hộ còn Thành viên khác ở lại nhưng tên Người tạo đổi thành "Thành viên cũ". Quỹ riêng xử lý như khi rời Hộ (FR-6). [ASSUMPTION]
    - Hộ mà người xoá là Thành viên duy nhất bị xoá cùng tài khoản.
    - Chủ hộ của Hộ còn Thành viên khác **không bị chặn xoá**: trong luồng xoá, app yêu cầu chọn Chủ hộ mới; bỏ qua → quyền Chủ hộ chuyển cho Người ghi vào Hộ sớm nhất, không có Người ghi thì cho Thành viên vào Hộ sớm nhất; Thành viên trẻ em không bao giờ được chọn (FR-47). [ASSUMPTION]
    - Người đang là người mua Gói trả phí: trước khi xoá, nhắc phải tự huỷ gói trên Google Play/App Store (app không huỷ thay) và mở trang quản lý gói của cửa hàng. Khi tài khoản bị xoá, Hộ được áp Gói đó về Gói Miễn phí theo FR-34. (Gói bán từ P3.)
    - Rút lại đồng ý xử lý dữ liệu (CR-1) xử lý như yêu cầu xoá tài khoản, qua cùng màn xác nhận hai bước. [ASSUMPTION]
    - (từ P3) App iOS có cùng luồng xoá trong app theo yêu cầu App Store.
  - Q14: thuộc "Cổng phát hành" của P1.

FR-32 [P2] Luồng làm quen (§4.10 — P2): Người dùng mới được dẫn qua: tạo Hộ hoặc nhập Lời mời → (tuỳ chọn) nhập từ Money Manager → tạo Tài khoản tiền đầu tiên → ghi Giao dịch đầu tiên → mời Thành viên. [ASSUMPTION: cả tính năng — tài liệu gốc chưa có]
  - Mỗi bước bỏ qua được và làm lại được sau trong cài đặt.
  - Người được mời vào Hộ có sẵn dữ liệu bỏ qua bước tạo Hộ và Tài khoản tiền.
  - Theo Ngôn ngữ giao diện (FR-43).

FR-33 [P3] (F12) Mua Gói trả phí: Chủ hộ và Người ghi (kể cả Người ghi tạm khoá) mua Premium hoặc AI Ultra Plus qua Google Play hoặc App Store, theo tháng hoặc năm, áp cho một Hộ mình chọn, và nâng/hạ giữa hai Gói.
  - Lúc mua chọn một Hộ mình là Chủ hộ hoặc Người ghi; mỗi Gói trả phí áp cho đúng một Hộ tại một thời điểm.
  - Người mua chuyển Gói sang Hộ khác của mình bất cứ lúc nào; Hộ mới có Gói ngay, Hộ cũ về Gói Miễn phí ngay (FR-34).
  - Gói đi theo người mua: người mua rời/bị xoá khỏi Hộ (FR-6) hay xoá tài khoản (FR-31) → Hộ mất Gói ngay, về Gói Miễn phí (FR-34). Người mua chọn Hộ khác để áp; lúc chưa chọn, Gói ở trạng thái chưa áp. [ASSUMPTION: trạng thái chưa áp]
  - Hộ đã có Gói đang áp → cảnh báo Thành viên khác trước khi thanh toán (Gói nào, ai mua, ngày hết hạn). Hộ được áp hai Gói hưởng Gói cao hơn; một Gói rời/hết hạn thì giữ Gói còn lại. [ASSUMPTION]
  - Nâng Premium → AI Ultra Plus hiệu lực ngay; hạ từ chu kỳ thanh toán sau, theo quy tắc cửa hàng. [ASSUMPTION]
  - Áp cho mọi Thành viên trên mọi thiết bị, kể cả bản web, trong ≤ 1 phút sau thanh toán thành công hoặc sau khi chuyển Gói.
  - Quyền lợi do máy chủ quyết định sau khi xác minh với cửa hàng; app không tự mở Gói.
  - Chỉ người mua huỷ/gia hạn được, qua cửa hàng; khôi phục giao dịch mua trên thiết bị mới được.
  - Mọi Thành viên thấy Gói đang áp, người mua, ngày hết hạn trong cài đặt Hộ.
  - Người mua bị đổi thành Người xem vẫn giữ Gói đang áp cho Hộ đó. [ASSUMPTION]
  - Bán theo tháng/năm, không bán trọn đời; giá chưa chốt (Q2), tham chiếu 39–59 nghìn/tháng, 149–449 nghìn/năm (§5).

FR-34 [P3] Hộ mất Gói trả phí: Gói đang áp hết hạn mà không gia hạn, hoặc rời Hộ cùng người mua → Hộ về Gói Miễn phí, không mất dữ liệu — trừ khi còn Gói trả phí khác đang áp. Hết hạn hiệu lực khi hết chu kỳ thanh toán; rời Hộ, chuyển Gói, xoá tài khoản hiệu lực ngay.
  - Không Thành viên nào bị xoá khỏi Hộ.
  - Hộ có > 1 Người ghi: Chủ hộ chọn một Người ghi giữ quyền ghi; còn lại thành Người ghi tạm khoá tới khi có Gói trả phí lại.
  - Chủ hộ chọn được từ khi app báo Gói sắp hết hạn (7 ngày trước), hoặc ngay khi mất Gói vì lý do khác; đổi lựa chọn được bất cứ lúc nào. Chưa chọn → Người ghi vào Hộ sớm nhất giữ quyền ghi. Người ghi đang giữ quyền ghi rời Hộ → Người ghi tạm khoá vào Hộ sớm nhất có lại quyền ghi. [ASSUMPTION]
  - Người ghi tạm khoá không chiếm chỗ Người xem; Chủ hộ đổi được Người ghi tạm khoá thành Người xem nếu còn chỗ (FR-6).
  - Hộ có Người ghi tạm khoá hoặc vượt giới hạn Gói Miễn phí vẫn giữ mọi Thành viên nhưng không mời thêm được tới khi có Gói trả phí lại hoặc tự giảm về giới hạn.
  - Quỹ chung vượt giới hạn theo FR-13. Ảnh đã tải vẫn giữ; ảnh mới bị chặn khi vượt dung lượng ảnh Gói Miễn phí (FR-19). [ASSUMPTION]
  - Hạn mức Lượt AI về mức Miễn phí từ lần đặt lại kế tiếp (00:00 giờ Việt Nam, FR-40). [ASSUMPTION]
  - Quảng cáo xuất hiện lại (FR-35).

FR-35 [P3] (F11) Quảng cáo: Gói Miễn phí trên app mobile hiển thị quảng cáo không cá nhân hoá (thời điểm §9.3). Vị trí, tần suất và các lần không hiện: Vuong chốt 11/12/2026 (sprint-change-proposal-2026-12-11-ads.md); không theo Money Manager.
  - Không quảng cáo nào chắn luồng ghi Giao dịch (từ lúc mở form tới lúc lưu xong); màn nhập liệu (form ghi, bàn phím số, bảng chọn Danh mục, mọi form) không bao giờ có quảng cáo.
  - Bốn vị trí: (1) Home: một thẻ native cao bằng một dòng Giao dịch dưới "Giao dịch gần đây", nhãn "QC", viền đứt, ✕ ẩn 24 giờ; không đẩy Ghi nhanh hay Period card xuống. (2) Sổ: thẻ native giữa hai khối ngày, khoảng một thẻ mỗi 8 ngày có Giao dịch, tối đa 3 mỗi Kỳ đang xem, không bao giờ trong một khối ngày. (3) Banner thích ứng ~50 dp cố định trên thanh dưới, chỉ ở Báo cáo, Tài khoản tiền, danh sách Kỳ; ẩn khi bàn phím mở và khi màn khoá app hiện. (4) Video toàn màn sau khi lưu Giao dịch **mới** từ form ghi trong app: "Đã lưu" (~0,8 giây) → về màn trước → đôi khi video, bỏ qua sau 5 giây, luôn đóng được; tối đa 1 lần mỗi 4 lần lưu, cách nhau ≥ 10 phút, tối đa 4 lần mỗi ngày; không bao giờ trong 3 ngày đầu sau khi tạo Hộ, khi "Lưu & tiếp", khi ghi từ widget / lối tắt ghi nhanh, khi nhập file, khi sửa/xoá, khi offline.
  - Mọi thẻ quảng cáo có link "Bỏ quảng cáo" tới màn Gói (FR-33). Không tải được (bị chặn, offline) → vị trí biến mất, không chỗ trống.
  - Chỉ tải sau đồng ý (CR-1); không đồng ý quảng cáo cá nhân hoá → không cá nhân hoá; ở P3 mọi quảng cáo không cá nhân hoá (CR-4, PRD Q-ADS-1). [ASSUMPTION]
  - Vị trí và tần suất chỉnh từ xa, không cần phát hành app (FR-36); các con số trên là mặc định. [ASSUMPTION: chỉnh từng con số]
  - Không quảng cáo trên bản web [ASSUMPTION: tài liệu kỹ thuật chỉ nói bản web giai đoạn đầu]; không quảng cáo khi Hộ có Gói trả phí; Thành viên trẻ em không bao giờ thấy quảng cáo.
  - Không chia sẻ dữ liệu chi tiêu với mạng quảng cáo (§7, CR-4): không số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ, Hộ, Thành viên.
  - Điều kiện trước khi bật: `app-ads.txt` trên website (FR-48).

FR-36 [P1] Cấu hình từ xa: Chủ sản phẩm bật/tắt tính năng, chỉnh giới hạn từng Gói (số Thành viên, số Quỹ chung, dung lượng ảnh, Lượt AI mỗi ngày), bật/tắt từng vị trí quảng cáo và tần suất quảng cáo (FR-35, từ P3; khoá `ads_*`, AD-32, Epic 17), và đặt phiên bản app tối thiểu.
  - App dưới phiên bản tối thiểu hiện màn hình bắt buộc cập nhật, không cho ghi tiếp.
  - Dùng thêm cho: tạm tắt Trợ lý AI khi vượt chi phí (NFR-4); mẫu nhận diện thông báo ngân hàng (backlog §9.4).

FR-37 [P3] Ghi bằng tin nhắn (§4.13 — P3): Chủ hộ và Người ghi nhắn cho Trợ lý AI một câu mô tả khoản thu/chi/chuyển và nhận lại Giao dịch đề xuất.
  - Ví dụ: "vừa mua đồ ăn sáng hết 20k" → Chi, 20.000đ, Danh mục ăn sáng (hoặc gần nhất trong Danh mục của Hộ), thời điểm hiện tại.
  - Hiểu số tiền đời thường: `20k`, `20 nghìn`, `1tr2`, `1,2 triệu`, `500 cành`. [ASSUMPTION: bộ cách viết cụ thể do UX/thử nghiệm chốt]
  - Hiểu thời gian tương đối: "hôm qua", "sáng nay", "thứ 7 tuần trước".
  - Một tin nhắn nhiều khoản ("cà phê 30k, gửi xe 5k") → nhiều Giao dịch đề xuất, xác nhận từng cái hoặc tất cả.
  - Thiếu số tiền → hỏi lại thay vì đoán; câu trả lời cho câu hỏi lại không tính thêm Lượt AI. [ASSUMPTION]
  - Trường tự suy ra (không có trong câu) được đánh dấu để Người dùng kiểm tra.
  - Tin không phải khoản thu/chi → trả lời chỉ hỗ trợ ghi Giao dịch, không tạo đề xuất; vẫn tính 1 Lượt AI.
  - Chung §4.13: cần mạng (mất mạng → báo cần mạng và mở form ghi tay); Người xem và Người ghi tạm khoá không dùng; không có gì vào sổ khi chưa xác nhận.

FR-38 [P3] Ghi bằng ảnh hoá đơn: Chủ hộ và Người ghi chụp/chọn ảnh hoá đơn gửi Trợ lý AI và nhận Giao dịch đề xuất.
  - Trích tổng tiền, ngày giờ, tên cửa hàng; hoá đơn nhiều món thuộc nhiều Danh mục → đề xuất Dòng tách (FR-18).
  - Ảnh được đính kèm vào Giao dịch khi xác nhận (FR-19) và tính vào dung lượng ảnh của Hộ.
  - Ảnh mờ, không phải hoá đơn, không đọc được tổng tiền → nói rõ lý do, mời chụp lại hoặc ghi tay; vẫn tính 1 Lượt AI.

FR-39 [P3] Xác nhận trước khi lưu: Mọi Giao dịch đề xuất hiện dạng thẻ đủ trường, sửa được trên thẻ, hai lựa chọn Xác nhận hoặc Bỏ.
  - Chỉ khi Xác nhận mới vào sổ và đồng bộ tới Thành viên khác.
  - Giao dịch vào sổ qua Trợ lý AI đánh dấu nguồn "Trợ lý AI" và lưu ai xác nhận.
  - Giao dịch đề xuất chưa xử lý giữ trong khung trò chuyện tới 00:00 giờ Việt Nam rồi tự huỷ. [ASSUMPTION]

FR-40 [P3] Hạn mức Lượt AI theo Gói: Mỗi Hộ mỗi ngày: **Miễn phí 5**, **Premium 50**, **AI Ultra Plus không giới hạn**.
  - Tính chung cả Hộ, không theo Thành viên; đặt lại 00:00 giờ Việt Nam. [ASSUMPTION: mốc đặt lại]
  - Tính 1 Lượt: mỗi tin nhắn hoặc ảnh gửi đi, kể cả tin ngoài chủ đề và ảnh không đọc được. [ASSUMPTION]
  - Không tính: sửa thẻ, xác nhận, bỏ; câu trả lời cho câu hỏi lại; lần gửi lỗi do hệ thống.
  - Số lượt còn lại luôn hiện trong khung trò chuyện (UJ-6: "Hộ còn 47/50 lượt hôm nay").
  - Hết lượt: báo hết, mở form ghi tay với nguyên văn câu vừa nhắn (nếu có) trong ô ghi chú, giới thiệu Gói cao hơn.
  - Gói Miễn phí trên app mobile: tự chọn xem video có thưởng để Hộ nhận thêm Lượt AI trong ngày (mặc định +5, tối đa 3 lần/ngày [ASSUMPTION: số lần]); thưởng chỉ cộng khi máy chủ nhận xác nhận của mạng quảng cáo (SSV, AD-32, Story 17.5). Không ở web, Gói trả phí, Thành viên trẻ em. (Vuong 11/12/2026.)
  - AI Ultra Plus có ngưỡng sử dụng hợp lý (Q10); vượt thì tạm chậm lại chứ không chặn hẳn; hành vi cụ thể chốt cùng Q10. [ASSUMPTION]
  - Hạn mức chỉnh từ xa (FR-36); con số tạm thời tới khi có ước tính chi phí mỗi Lượt AI (§5).

FR-41 [P3] Đề xuất theo thói quen của Hộ: Trợ lý AI dùng Danh mục, Tài khoản tiền, Mẫu giao dịch của chính Hộ, không tự tạo Danh mục mới. Tài khoản tiền chỉ gồm cái người nhắn được xem (Quỹ chung và Quỹ riêng của chính người nhắn, không gồm Quỹ riêng của người khác). Đề xuất Chuyển khoản không có Danh mục.
  - Thành viên sửa Danh mục trên thẻ → lần sau câu tương tự trong Hộ ưu tiên Danh mục đã sửa. [ASSUMPTION]
  - Tài khoản tiền mặc định khi câu không nói rõ: tài khoản Thành viên đó dùng gần nhất. [ASSUMPTION]

FR-42 [P3] Đồng ý và bật/tắt Trợ lý AI: Lần đầu dùng, Người dùng được giải thích dữ liệu nào gửi tới nhà cung cấp AI và phải đồng ý riêng (CR-9). [ASSUMPTION: đồng ý riêng, tách khỏi đồng ý ở CR-1] Người dùng tắt được cho mình; Chủ hộ tắt được cho cả Hộ.
  - Tắt không ảnh hưởng Giao dịch đã ghi.
  - Thành viên trẻ em không dùng Trợ lý AI (FR-47).

FR-43 [P1] Chọn ngôn ngữ giao diện: Người dùng chọn tiếng Việt hoặc tiếng Anh trong cài đặt; lần đầu mở app mặc định theo ngôn ngữ thiết bị.
  - P1: khung đa ngôn ngữ đủ, tiếng Việt hoàn chỉnh; tiếng Anh có thể chưa đủ (chỗ chưa dịch hiện tiếng Việt); ngôn ngữ thiết bị chưa hỗ trợ → mặc định tiếng Việt. (từ P2) tiếng Anh hoàn chỉnh mọi màn hình; ngôn ngữ chưa hỗ trợ → mặc định tiếng Anh. [ASSUMPTION]
  - Đổi ngôn ngữ hiệu lực ngay, không cần đăng nhập lại, đồng bộ theo Người dùng trên mọi thiết bị.
  - Mọi chữ do app tạo theo ngôn ngữ đã chọn: màn hình, thông báo lỗi, thông báo đẩy và nhắc (FR-28, FR-29, FR-56), email, luồng làm quen (FR-32), màn đồng ý và chính sách bảo mật (CR-1, CR-2), file xuất (tên cột FR-31), file Excel mẫu (FR-57).
  - Bản web dùng cùng lựa chọn ngôn ngữ với app.
  - (từ P2) Trang giới thiệu trên Google Play/App Store có cả hai ngôn ngữ.
  - Ngôn ngữ thuộc Người dùng, không thuộc Hộ; cùng Hộ có thể người tiếng Việt, người tiếng Anh.

FR-44 [P1] Dữ liệu người dùng không bị dịch: Tên Danh mục, Tài khoản tiền, Quỹ, Mẫu giao dịch, ghi chú là dữ liệu của Hộ, hiện đúng như người tạo nhập, không tự dịch khi đổi ngôn ngữ.
  - Bộ Danh mục mặc định của Hộ mới tạo theo ngôn ngữ người tạo Hộ; sau đó là dữ liệu Hộ như mọi Danh mục. [ASSUMPTION]

FR-45 [P1] Định dạng theo ngôn ngữ: Số tiền và ngày giờ hiển thị theo quy ước ngôn ngữ đã chọn (`20.000 ₫`, `24/11/2026` tiếng Việt; `₫20,000`, `Nov 24, 2026` tiếng Anh), độc lập với Tiền chính. Ngày đầu tuần theo cài đặt Hộ (FR-23), không theo ngôn ngữ.
  - Ô nhập hiểu dấu phân cách theo Ngôn ngữ giao diện. Tiền tệ không có phần thập phân (VND): cả `.` và `,` là phân cách hàng nghìn. Ô nhập luôn hiện số tiền đã hiểu trước khi lưu. [ASSUMPTION]
  - Tiền tệ có phần thập phân (USD, EUR): dấu thập phân theo ngôn ngữ (Việt `,`, Anh `.`), dấu còn lại là phân cách hàng nghìn; số chữ số thập phân không vượt chuẩn tiền tệ. Ví dụ tiếng Việt `1.500,5` USD = 1.500,5 đô; tiếng Anh `1,500.5`. Hiển thị luôn đủ số chữ số (`1.500,50 US$`). [ASSUMPTION]

FR-46 [P3] Trợ lý AI song ngữ: Trợ lý AI hiểu tin nhắn tiếng Việt, tiếng Anh (kể cả trộn trong một câu) và trả lời theo Ngôn ngữ giao diện của Người dùng. [ASSUMPTION: Trợ lý AI song ngữ ngay khi ra mắt]
  - "just bought breakfast 20k" cho kết quả tương đương "vừa mua đồ ăn sáng hết 20k".
  - Đọc được hoá đơn in tiếng Việt hoặc tiếng Anh.

FR-47 [P2] Thành viên trẻ em: Chủ hộ đánh dấu một Thành viên (khi tạo Lời mời hoặc sau đó trong cài đặt Hộ) là Thành viên trẻ em; chỉ Chủ hộ sửa được dấu này. [ASSUMPTION: cách đánh dấu; ngưỡng dưới 16 tuổi — Q12]
  - Lời mời cho Thành viên trẻ em chỉ dùng được sau khi Chủ hộ xác nhận một trong hai: mình là cha mẹ/người giám hộ, hoặc đã có đồng ý của cha mẹ/người giám hộ. Lưu bằng chứng (ai, lúc nào, phiên bản điều khoản) (CR-8).
  - Khi lên P2, Chủ hộ của Hộ tạo ở P1 được nhắc rà soát và đánh dấu Thành viên trẻ em đã có trong Hộ.
  - Thành viên trẻ em không bao giờ thấy quảng cáo (FR-35, từ P3), không dùng Trợ lý AI, không nhận quyền Chủ hộ (kể cả khi Chủ hộ xoá tài khoản, FR-31). [ASSUMPTION]

FR-48 [P2] Website công khai (§4.15 — P2): Chủ sản phẩm đăng website công khai gồm trang giới thiệu, chính sách bảo mật, điều khoản, link tới bản web (FR-21), bằng tiếng Việt và tiếng Anh. [ASSUMPTION: tài liệu kỹ thuật có trang giới thiệu và app-ads.txt nhưng chưa thành yêu cầu]
  - Tên miền trùng địa chỉ developer website khai báo trên Google Play/App Store.
  - (từ P3) Trước khi bật quảng cáo (FR-35), website có `app-ads.txt` hợp lệ theo mạng quảng cáo (addendum §1).
  - Lưu ý: chính sách bảo mật **tối thiểu** tiếng Việt phải có từ P1 (CR-2, §9.1) dù FR-48 là P2.

FR-49 [P2] Khôi phục từ file xuất của OurMoney: Chủ hộ tạo Hộ mới từ file JSON do OurMoney xuất (FR-31), để khôi phục hoặc chuyển dữ liệu. [ASSUMPTION: tính năng mới]
  - Luôn vào Hộ mới, không trộn vào Hộ đang có (tránh trùng). [ASSUMPTION]
  - Xem trước như FR-30; file hỏng hoặc khác phiên bản định dạng báo lỗi rõ.
  - Thành viên không khôi phục theo; Giao dịch giữ tên Người tạo dạng chữ; Chủ hộ mời lại qua Lời mời (FR-4). [ASSUMPTION]
  - File chỉ có những gì người xuất được xem: Quỹ riêng của người xuất thành Quỹ riêng của người khôi phục; Quỹ riêng của người khác không có → Hộ mới chỉ thấy Chuyển khoản vào/ra, phía Quỹ ghi "Quỹ riêng", không mở được (như Quỹ riêng của Thành viên đã rời, FR-6). [ASSUMPTION]
  - Người dùng không cần tự giữ file để an toàn: đã sao lưu ở máy chủ (NFR-9).

FR-50 [P1] Chuyển khoản tính như Chi: Với từng Tài khoản tiền loại tiết kiệm, bảo hiểm, đầu tư hoặc khoản vay, Chủ hộ bật được "Chuyển khoản tính như Chi" (mặc định tắt). Bật → mọi Chuyển khoản nội bộ **vào** tài khoản đó tính là Chi trong báo cáo (FR-24) và tổng Thu/Chi của sổ (FR-25). Ngoại lệ có chủ đích với quy tắc §3, theo Money Manager.
  - Vẫn là Chuyển khoản nội bộ: không Danh mục; Số dư hai bên tính như mọi Chuyển khoản.
  - Trong báo cáo theo Tài khoản tiền và theo Quỹ, khoản Chi này thuộc Tài khoản tiền nguồn (ví dụ đóng bảo hiểm từ "Quỹ chi tiêu nhà" là Chi của Quỹ đó) → tổng các dòng = tổng Chi của sổ. [ASSUMPTION]
  - Bật/tắt áp cho cả Chuyển khoản cũ lẫn mới; báo cáo tính lại. [ASSUMPTION]
  - Chuyển khoản **ra** (rút tiết kiệm, nhận tiền bảo hiểm) vẫn là Chuyển khoản, không tính là Thu. [ASSUMPTION: kiểm tra trên máy đang dùng MM]
  - Trong báo cáo theo Danh mục: một dòng riêng mang tên Tài khoản tiền đích. [ASSUMPTION: kiểm tra trên máy đang dùng MM] Không vào Ngân sách theo Danh mục (FR-26) vì không có Danh mục. [ASSUMPTION]
  - Áp cả cho widget tổng (FR-22) và Carry-over (FR-54).
  - Rủi ro §11: kiểm tra trên máy MM **trước bước kiến trúc**.

FR-51 [P1] Sao chép Giao dịch: Chủ hộ và Người ghi sao chép một Giao dịch thành Giao dịch mới, chọn **giữ ngày gốc** hoặc **lấy ngày hôm nay**. (Theo Money Manager.)
  - Bản sao mở ở form ghi để sửa trước khi lưu, rồi là Giao dịch độc lập với Người tạo là người sao chép. [ASSUMPTION]
  - Không chép ảnh (FR-19), Lịch sử sửa, liên kết Giao dịch định kỳ và Trả góp. [ASSUMPTION]
  - Gốc là Chuyển khoản vào/ra Quỹ riêng của người khác → bản sao để trống phía Quỹ riêng đó để người sao chép chọn lại Tài khoản tiền (FR-13). [ASSUMPTION]

FR-52 [P1] Sửa hàng loạt: Chủ hộ và Người ghi chọn nhiều Giao dịch, hoặc chọn tất cả kết quả tìm kiếm/lọc (FR-25), rồi cùng lúc đổi ngày, ghi chú và trường khác, hoặc xoá. (Theo Money Manager.)
  - Trường đổi cùng lúc: ngày, ghi chú, Tài khoản tiền, Danh mục, Tag. [ASSUMPTION: danh sách trường ngoài ngày và ghi chú]
    - Danh mục chỉ áp cho Giao dịch cùng loại (Danh mục Chi cho Chi, Thu cho Thu).
    - Tài khoản tiền chỉ áp cho Thu, Chi; Chuyển khoản trong lựa chọn bị bỏ qua với trường này.
    - Số Giao dịch bị bỏ qua nêu rõ trên màn xác nhận. [ASSUMPTION]
  - Trước khi áp, hiện số Giao dịch sẽ đổi và xin xác nhận. Mỗi Giao dịch bị đổi có một mục Lịch sử sửa (FR-15); xoá hàng loạt là xoá mềm (FR-14).
  - Tài khoản tiền mới chỉ chọn trong những cái người sửa được xem (kể cả Quỹ riêng của chính họ). Chuyển khoản vào/ra Quỹ riêng của người khác không chọn được để sửa hàng loạt (FR-13).

FR-53 [P1] Trả góp: Khi ghi khoản Chi trên thẻ tín dụng (FR-9), Chủ hộ và Người ghi chọn được trả góp n tháng. (Theo Money Manager.) Mua trả góp ngoài thẻ (công ty tài chính) ghi bằng Tài khoản tiền loại khoản vay (FR-10).
  - **Cả số tiền là một khoản Chi vào ngày mua** (chủ sản phẩm 25/11/2026): báo cáo, Ngân sách, dư nợ thẻ tính đủ từ ngày mua. Không ghi thêm Giao dịch cho từng phần → không Chi bị đếm hai lần.
  - Theo dõi Trả góp chỉ hiện: đã trả x/n, số tiền còn lại, tổng số tiền. Mỗi phần = tổng / n; phần lẻ do chia không hết dồn vào phần đầu. Một phần tính là đã trả khi nó đến hạn trong một chu kỳ sao kê đã chốt. [ASSUMPTION: x/n tính theo chu kỳ sao kê đã chốt]
  - Phần đến hạn mỗi chu kỳ chỉ dùng tính số phải trả của thẻ (FR-9), thay cho cả khoản.
  - Sửa hoặc dừng Trả góp (tất toán sớm): khoản Chi gốc giữ nguyên; các phần chưa đến hạn tính lại hoặc dồn hết vào chu kỳ sao kê kế tiếp. [ASSUMPTION]
  - Chỉ thẻ tín dụng có Trả góp (chủ sản phẩm xác nhận 25/11/2026).

FR-54 [P1] Chuyển số dư sang Kỳ sau (Carry-over): Chủ hộ bật được cài đặt Hộ "Chuyển số dư sang Kỳ sau" (mặc định tắt). Bật → số Còn lại (Thu − Chi) cuối mỗi Kỳ chuyển sang đầu Kỳ kế tiếp trên các cách xem sổ (FR-25); Còn lại Kỳ mới tính cả phần chuyển sang. (Theo Money Manager.) Miễn phí.
  - Phần chuyển sang là một dòng riêng đầu Kỳ, không phải Giao dịch, đã gồm phần chuyển từ các Kỳ trước nữa. Chuỗi bắt đầu từ Kỳ đầu tiên có Giao dịch trong Hộ, kể cả dữ liệu nhập từ Money Manager (FR-30), dù cài đặt bật sau. [ASSUMPTION: điểm bắt đầu — kiểm tra trên máy đang dùng MM]
  - Dòng chuyển sang hiện ở Ngày, Lịch, Tổng kết; Tuần và Tháng không có. [ASSUMPTION: kiểm tra trên máy đang dùng MM]
  - Còn lại tính theo quy tắc tổng FR-25 (gồm ngoại lệ FR-50) và theo quyền xem (FR-13).
  - Màn Tài khoản tiền luôn hiện Số dư luỹ kế, dù bật hay tắt.
  - Dòng chuyển sang không tính vào báo cáo Thu/Chi (FR-24) hay Ngân sách (FR-26). [ASSUMPTION: kiểm tra trên máy đang dùng MM]

FR-55 [P1] Ghi chú theo ngày: Chủ hộ và Người ghi tạo, sửa, xoá Ghi chú theo ngày: nội dung chữ gắn với một ngày, không phải Giao dịch, không có số tiền, tuỳ chọn một màu. (Theo Money Manager — tab Note.)
  - Một ngày có thể có nhiều Ghi chú. Hiện ở cách xem Ngày và Lịch (FR-25), có danh sách riêng, tìm được.
  - Mọi Thành viên của Hộ thấy mọi Ghi chú theo ngày. [ASSUMPTION: cả Hộ thấy]
  - Ghi, sửa được khi mất mạng, đồng bộ như Giao dịch (FR-20); có trong file xuất (FR-31). [ASSUMPTION]

FR-56 [P1] Nhắc ghi sổ hằng ngày: Chủ hộ và Người ghi bật được nhắc ghi sổ hằng ngày vào giờ tự chọn; mặc định tắt. (Theo Money Manager.)
  - Cài đặt theo từng Người dùng và từng thiết bị. [ASSUMPTION: theo thiết bị]
  - **App Android:** thông báo cục bộ hẹn giờ trên thiết bị, chạy cả khi mất mạng.
  - **Bản web (kể cả iPhone), P1 mức cố gắng:** thông báo đẩy từ máy chủ; chỉ tới khi thiết bị có mạng lúc đến giờ và Người dùng đã cho phép thông báo; trên iPhone chỉ khi bản web đã thêm vào màn hình chính (iOS 16.4+). Trình duyệt có thể trễ hoặc không hiện; app không hứa nhắc luôn tới. (addendum §10) [ASSUMPTION: có nhắc trên bản web ở P1]
  - Nội dung không chứa số tiền, tên Tài khoản tiền hay tên Quỹ (FR-13); theo Ngôn ngữ giao diện (FR-43). Chạm vào nhắc mở form ghi Giao dịch.
  - Nhắc trên Android có thêm nút "Ghi ngay" mở S11 tab Chi (chủ sản phẩm 07/12/2026).

FR-57 [P1] Nhập hàng loạt từ file Excel theo mẫu: Chủ hộ tải file Excel mẫu trong app, điền Giao dịch (từ bất kỳ nguồn nào) rồi nhập hàng loạt vào Hộ. (Theo Money Manager.)
FR-58 [P1] Kết nối AI qua MCP: Thành viên tạo/thu hồi kết nối (mã kết nối; giai đoạn 2 OAuth cho claude.ai), mỗi kết nối gắn một lần làm Thành viên, Chủ hộ bật/tắt cho Hộ (mặc định tắt), đồng ý riêng lần đầu.
FR-59 [P1] AI đọc sổ qua MCP: Tài khoản tiền, Danh mục, Giao dịch trong khoảng ngày, đúng phạm vi Thành viên thấy trong app; không lộ Quỹ riêng người khác; không trả Số dư/tổng.
FR-60 [P1] AI đề xuất thêm/sửa/xoá Giao dịch; Thành viên xác nhận trong app (S42), app ghi qua LedgerWriter, nguồn "AI".
  - Cột mẫu: ngày giờ, loại (Thu, Chi, Chuyển khoản nội bộ), số tiền, tiền tệ, Tài khoản tiền, Tài khoản tiền đích, tỷ giá và số tiền đích (Chuyển khoản khác tiền tệ), phí, Danh mục, Danh mục con, ghi chú, Tag. Không có cột Quỹ. Tên cột theo Ngôn ngữ giao diện (FR-43). [ASSUMPTION: bộ cột của mẫu]
  - Xem trước, báo dòng hợp lệ và từng dòng lỗi kèm lý do, ánh xạ Danh mục/Tài khoản tiền, chống nhập trùng như FR-30.
  - Cột Tài khoản tiền chỉ nhận Tài khoản tiền người nhập được xem, kể cả Quỹ riêng của chính họ (FR-13). Dòng Chuyển khoản bỏ qua cột Danh mục (FR-14).
  - File Excel xuất từ OurMoney (FR-31) dùng cùng bộ cột nên nhập lại được qua FR-57. [ASSUMPTION]
FR-61 [P1] Thông báo chung từ OurMoney: chủ sản phẩm gửi tin tới mọi người dùng, không phát hành app, không dựng máy chủ cho mỗi lần gửi; để báo tin mới và chạy flash sale cho Gói trả phí (FR-33, từ P3). (Chủ sản phẩm 08/12/2026.)
  - Thông báo đẩy tới mọi thiết bị đã đăng nhập (Android; web qua Web Push mức cố gắng), theo Ngôn ngữ giao diện; soạn và hẹn giờ trên Firebase; `dev` và `prod` tách riêng; Android có kênh riêng "Thông báo chung".
  - Cài đặt "Thông báo từ OurMoney" theo thiết bị, mặc định bật [ASSUMPTION]; không tự xin quyền, quyền xin như FR-56 khi bật công tắc.
  - Banner đóng được ở Home, cấu hình từ xa (FR-36): tiêu đề, nội dung, nút tuỳ chọn, bắt đầu/kết thúc, nhóm nhận (mọi người / Gói Miễn phí / Gói trả phí) [ASSUMPTION]; đóng thì không hiện lại trên máy đó; không chặn ghi; offline dùng cấu hình gần nhất.
  - Chạm chỉ mở màn trong danh sách cho phép (Home, Sổ, Báo cáo, Tài khoản, màn Gói trả phí kèm ưu đãi); còn lại về Home; không mở web ngoài.
  - Nội dung chữ thường, giới hạn độ dài, không có dữ liệu sổ của ai; giá Gói được phép. Mọi Vai trò nhận. Thống kê (sau đồng ý) chỉ mang mã thông báo.
FR-62 [P1] Đám tiệc: Chủ hộ và Người ghi tạo, sửa, xoá (mềm), khôi phục Đám tiệc (loại gợi ý + tự thêm, tên, ngày, địa điểm, dịch vụ, Ngân sách dự kiến, khoản dự kiến, trạng thái Sắp tới/Đã qua/Đã xong, ghi chú); danh sách S48; ghi offline; thuộc sổ chung. (Thêm 08/12/2026; không theo Money Manager.)
FR-63 [P1] Chi phí và Thu của Đám tiệc: Thu/Chi gắn một Đám tiệc (ô Đám tiệc ở S11; Chuyển khoản không gắn), là Giao dịch thường trên Tài khoản tiền hay Quỹ thật sự nhận/trả tiền, tính vào Số dư của nó, Sổ và mọi Báo cáo; dòng gọn như dòng thường cộng một nhãn Đám tiệc, chi tiết chỉ ở S49 (Vuong xác nhận 08/12); lọc theo Đám tiệc ở Sổ, S14; Báo cáo lọc Tất cả / một Đám tiệc / Không tính Đám tiệc; file xuất có cột và trường Đám tiệc.
FR-64 [P1] Khách mời và Tiền mừng: danh sách Khách mời (họ tên, quan hệ gợi ý + tự thêm, Tiền mừng, số người đi cùng, có đến, hình thức nhận, quà hiện vật chỉ ghi chú, ghi chú; từ Epic 16 vàng mừng theo số lượng vào Tài khoản vàng — Vuong 08/12), Thêm nhanh, tìm/sắp xếp/lọc, Tra cứu Khách mời qua mọi Đám tiệc; Khách mời không là Giao dịch, Tiền mừng vào sổ bằng vài khoản Thu gắn Đám tiệc, có đối chiếu và "Ghi phần chênh vào sổ".
FR-65 [P1] Tổng kết, biểu đồ và Excel của Đám tiệc: Thu, Chi, Tổng = Thu − Chi gắn Đám tiệc (có dấu, dương màu Thu, âm màu Chi; không gọi là lời/lỗ — Vuong xác nhận 08/12), Ngân sách, Còn lại/Vượt, Tiền mừng, số người dự; biểu đồ Chi theo Danh mục, Ngân sách theo khoản dự kiến, Tiền mừng theo quan hệ; file Excel mẫu (Khách mời, Chi phí), nhập có xem trước/dòng lỗi/chống trùng/hoàn tác, xuất một Đám tiệc.
  - Theo quyền xem (FR-13): khoản Chi gắn Đám tiệc trong Quỹ riêng của người khác không vào tổng của người xem.
  - NFR riêng: tổng kết và biểu đồ ≤ 1 giây với 1.000 Khách mời, 200 khoản Chi [ASSUMPTION]; Analytics, log, báo lỗi không mang tên Đám tiệc, dữ liệu Khách mời.
FR-66 [P1] Tài khoản vàng: Chủ hộ tạo, sửa, ẩn, xoá, khôi phục Tài khoản tiền loại Vàng; Loại vàng (tên tự đặt, đơn vị chỉ / lượng (cây) / gram, giá quy đổi, nguồn giá) tạo ngay trong form, dùng chung cho nhiều Tài khoản vàng; Số dư là số lượng vàng kèm giá trị quy đổi; Thu/Chi vàng, mua/bán vàng bằng Chuyển khoản khác tiền tệ, điều chỉnh số dư; nhóm mặc định "Vàng", là một tài sản riêng, Tính vào tổng như mọi Tài khoản tiền. Tài khoản vàng thuộc sổ chung, Loại vàng của Hộ chỉ Chủ hộ tạo; Chủ hộ và Người ghi tạo được **Quỹ riêng bằng vàng** (tiền tệ là một Loại vàng của Hộ hoặc một **Loại vàng riêng** chính người đó tạo trong vùng riêng; định giá theo giá của Loại vàng đó; riêng tư theo FR-13, Chủ hộ không ngoại lệ) (Vuong xác nhận 08/12, Q-GOLD-4); không Chuyển khoản tính như Chi; không lãi/lỗ. (Thêm 08/12/2026; không theo Money Manager.)
FR-67 [P1] Giá quy đổi và giá trị của vàng: mỗi Loại vàng có giá quy đổi hiện hành (Tiền chính cho 1 đơn vị) cạnh tỷ giá Tiền tệ phụ; giá trị Tài khoản vàng và Quỹ riêng bằng vàng = số lượng × giá hiện hành lúc xem (khác có chủ đích với FR-11), dùng ở Tài khoản tiền, tổng tài sản, tài sản ròng; giá thị trường của vàng là giá mua vào, biểu đồ tài sản ròng theo giá hôm nay cho mọi điểm (Vuong xác nhận 08/12, Q-GOLD-2, Q-GOLD-3); Giao dịch vàng lưu giá quy đổi riêng, báo cáo Thu/Chi, Ngân sách, Đám tiệc quy đổi theo giá đã lưu; đổi giá không đổi Giao dịch cũ.
FR-68 [P1] Cập nhật giá vàng và tỷ giá tự động: hàm máy chủ lấy giá vàng (SJC + một nơi bán dự phòng) và tỷ giá (Vietcombank + ExchangeRate-API dự phòng) từ nguồn công khai mỗi giờ 07:00–22:00, mỗi nguồn chỉ bật sau khi kiểm điều khoản hoặc xin được phép, nhập tay luôn dùng được (Vuong xác nhận 08/12, Q-GOLD-1); giá là gợi ý kèm giờ và nguồn; Chủ hộ "Áp dụng" từng giá hoặc nhiều giá (sheet Cập nhật giá), hoặc bật "Tự áp dụng giá thị trường" (mặc định tắt); Thành viên khác dùng giá thị trường cho riêng một Giao dịch; giá > 24 giờ ghi "có thể đã cũ", > 72 giờ không tự áp dụng; offline dùng giá cuối; Giao dịch cũ không đổi.
  - NFR riêng: giá mới tới app ≤ 2 giờ trong khung giờ cập nhật [ASSUMPTION]; không dữ liệu người dùng tới nguồn giá; test không gọi nguồn thật.
FR-72 [P1] Bật Ăn uống cho Hộ và đồng ý: Chủ hộ bật/tắt module Ăn uống (mặc định tắt); bật lần đầu qua màn đồng ý dữ liệu sức khoẻ (cả Hộ thấy; chỉ lập hồ sơ cho người đã đồng ý), lưu bằng chứng, cần mạng; tắt chỉ ẩn lối vào. Lối vào: mục "Ăn uống" trong hub Hộ và Cài đặt + thẻ "Hôm nay ăn gì" ở Home [ASSUMPTION]; ba tab Hôm nay · Đi chợ · Cá nhân. Chủ hộ, Người ghi sửa mọi dữ liệu Ăn uống; Người xem, Người ghi tạm khoá [ASSUMPTION: như Người xem] chỉ tự ghi trên hồ sơ gắn với chính mình — trạng thái và lượng món của mình, món phát sinh cho mình, lần cân của mình (Vuong chốt 13/12/2026, Q-NUT-2); không sửa thực đơn người khác, hồ sơ và mục tiêu (kể cả của mình [ASSUMPTION]), Thực phẩm, dấu Đã mua [ASSUMPTION], không áp dụng đề xuất AI. Mọi dữ liệu Ăn uống thuộc phần chung của Hộ (Vuong 13/12). Offline như ghi sổ, trừ bật module, lập hồ sơ, nhập file, xoá hẳn, AI.
  - Xoá hẳn một hồ sơ (Chủ hộ hoặc chính người đó) xoá cả thực đơn và nhật ký cân; người được gắn rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản → hồ sơ của họ cùng thực đơn và nhật ký cân bị xoá hẳn (Vuong chốt 13/12/2026, Q-NUT-6).
FR-73 [P1] Hồ sơ ăn uống và mục tiêu: hồ sơ cho một Thành viên hoặc một người không dùng app (tối đa 10 mỗi Hộ, một mỗi Thành viên [ASSUMPTION]); xác nhận đồng ý khi lập (cần mạng); các trường giới tính, tuổi, chiều cao, cân bắt đầu, mức vận động (1,2 / 1,375 / 1,55 / 1,725 / 1,9), ngày bắt đầu, cân mục tiêu, số tuần, mức tối thiểu (mặc định Nữ 1.200 / Nam 1.500), dung sai %, protein g/kg, chất béo %.
  - App tính, không lưu, khớp file Excel: BMR Mifflin-St Jeor, TDEE, BMI, tổng thâm hụt (kg × 7.700), thâm hụt/ngày và /tuần, ★ mục tiêu ngày = max(TDEE − thâm hụt/ngày, mức tối thiểu), mục tiêu tuần, thâm hụt áp dụng, số tuần nếu ăn đúng, số tuần tối thiểu, protein/chất béo/carb, đánh giá kế hoạch (năm câu theo thứ tự). "Công cụ ước tính, không thay thế tư vấn y tế."
FR-74 [P1] Thực phẩm: danh sách chung của Hộ (tên, tên ngắn, đơn vị, gram mỗi đơn vị, kcal/P/C/F trên 100 g, nhóm, khẩu phần gợi ý, ⭐, thứ tự, cách mua Tự nấu / Mua sẵn, ghi chú); tìm, lọc nhóm; xoá mềm, món cũ vẫn tính; không có bộ mặc định [ASSUMPTION].
FR-75 [P1] Thực đơn và Hôm nay: món theo người, ngày, bữa (sáng · trưa · phụ · tối) với Thực phẩm, số lượng, cách nấu, ghi chú, trạng thái Chưa đánh dấu / Đã ăn / Không ăn, món phát sinh; xem hôm nay, mai, ngày bất kỳ, Cả nhà (gộp món giống nhau) hoặc từng người; đánh dấu, đổi lượng, đổi món, thêm món phát sinh, lên thực đơn cho nhiều người, chép ngày [ASSUMPTION]; kcal và protein thực tế mỗi người so với ★ ngày và mục tiêu tuần; trạng thái ngày như file Excel. Kế hoạch = mọi món trừ phát sinh; thực tế = mọi món trừ Không ăn.
FR-76 [P1] Đi chợ: khoảng bữa gợi ý (Tối nay + Sáng·Trưa·Phụ mai, Tối nay + Sáng mai, Cả ngày hôm nay, Cả ngày mai, Cuối tuần) hoặc tuỳ chọn; gộp món chưa Không ăn của mọi hồ sơ theo Thực phẩm, cộng lượng, quy gram, nhóm theo nhóm Thực phẩm, phần từng người; xem theo bữa; mục Mua sẵn / ăn ngoài riêng [ASSUMPTION — Q-NUT-3]; dấu "Đã mua" dùng chung theo khoảng, đồng bộ thời gian thực, bỏ hết được; Gửi danh sách qua bảng chia sẻ / Web Share / bộ nhớ tạm (Zalo), định dạng [ASSUMPTION].
FR-77 [P1] Cân nặng, thâm hụt và bảng 7 tuần: nhật ký cân (ngày, kg, ghi chú) so với cân kế hoạch (start − min(max(0, d − start) × thâm hụt áp dụng, tổng) / 7.700; ngưỡng 0,2 kg [ASSUMPTION]); biểu đồ cân thực tế so với kế hoạch và mục tiêu; thâm hụt theo ngày, tuần, luỹ kế, ước giảm; bảng 7 tuần theo tuần kế hoạch với hàng Cả kế hoạch; mục tiêu tuần ★ × 7 [ASSUMPTION — Q-NUT-1].
FR-78 [P1] Nhập file Excel Ăn uống: đọc trên máy (sheet Thực phẩm, Thực đơn <tên>, Hồ sơ <tên>), không cố định tên người, ghép người với hồ sơ có sẵn / hồ sơ mới gắn Thành viên / hồ sơ mới không gắn ai (đồng ý như FR-73); xem trước, dòng lỗi; nhập lại không trùng (bản trong app giữ nguyên [ASSUMPTION — Q-NUT-4]); hoàn tác một lần nhập; cần mạng. Định dạng: `docs/nutrition-excel-format.md`.
FR-79 [P1] Thực đơn từ AI qua MCP: AI của Thành viên (claude.ai, kết nối FR-58) đọc Thực phẩm, hồ sơ và mục tiêu, thực đơn (≤ 31 ngày) và đề xuất thực đơn 1–7 ngày cho một người (Thêm vào / Thay món chưa đánh dấu); đề xuất chờ trong app, xem trước kcal/protein mỗi ngày so với mục tiêu, Áp dụng hoặc Bỏ (Chủ hộ, Người ghi); cần công tắc "Cho AI đọc và đề xuất thực đơn" của Chủ hộ [ASSUMPTION — Q-NUT-5]; app không gọi mô hình AI, không API key.
  - NFR riêng của Ăn uống: Hôm nay và Cá nhân ≤ 1 giây với 4 hồ sơ, 35.000 món, 500 Thực phẩm [ASSUMPTION]; Analytics, log, báo lỗi, `audit_log`, thông báo không mang tên món, lượng, kcal, cân nặng, chỉ số cơ thể, ghi chú, tên hồ sơ; test chỉ dùng file Excel giả.

FR-61 [P1] Thông báo chung từ OurMoney: chủ sản phẩm gửi tin tới mọi người dùng, không phát hành app, không dựng máy chủ cho mỗi lần gửi; để báo tin mới và chạy flash sale cho Gói trả phí (FR-33, từ P3). (Chủ sản phẩm 08/12/2026.)
  - Thông báo đẩy tới mọi thiết bị đã đăng nhập (Android; web qua Web Push mức cố gắng), theo Ngôn ngữ giao diện; soạn và hẹn giờ trên Firebase; `dev` và `prod` tách riêng; Android có kênh riêng "Thông báo chung".
  - Cài đặt "Thông báo từ OurMoney" theo thiết bị, mặc định bật [ASSUMPTION]; không tự xin quyền, quyền xin như FR-56 khi bật công tắc.
  - Banner đóng được ở Home, cấu hình từ xa (FR-36): tiêu đề, nội dung, nút tuỳ chọn, bắt đầu/kết thúc, nhóm nhận (mọi người / Gói Miễn phí / Gói trả phí) [ASSUMPTION]; đóng thì không hiện lại trên máy đó; không chặn ghi; offline dùng cấu hình gần nhất.
  - Chạm chỉ mở màn trong danh sách cho phép (Home, Sổ, Báo cáo, Tài khoản, màn Gói trả phí kèm ưu đãi); còn lại về Home; không mở web ngoài.
  - Nội dung chữ thường, giới hạn độ dài, không có dữ liệu sổ của ai; giá Gói được phép. Mọi Vai trò nhận. Thống kê (sau đồng ý) chỉ mang mã thông báo.

FR-69 [P3] Nguồn quyền lợi Gói (thêm 11/12/2026; Vuong chốt: Premium miễn phí cho gia đình, quà tặng khuyến mãi, cấp và thu hồi từ trang quản trị): Gói của Hộ đến từ mua qua cửa hàng, quà tặng của OurMoney (1, 3, 12 tháng hoặc trọn đời, kèm lý do) hay mã ưu đãi; Hộ hưởng Gói cao nhất đang hiệu lực.
  - Quà tặng và mã đi theo người nhận như Gói mua: áp cho một Hộ người đó là Chủ hộ hoặc Người ghi; rời Hộ → Hộ mất Gói đó (FR-34). (Vuong chốt 11/12/2026, PRD Q-ADM-2)
  - Người vận hành thu hồi được quà tặng, mã đã đổi (gian lận); Gói mua thì hoàn tiền, thu hồi trên Google Play Console / RevenueCat.
  - Mọi Thành viên thấy Gói, nguồn và hạn trong cài đặt Hộ.
FR-70 [P3] Mã ưu đãi (thêm 11/12/2026): người vận hành tạo mã theo lô (tiền tố, số mã, thời hạn, hạn đổi, số lần dùng); Người dùng nhập mã trên web và Android để nhận Premium có thời hạn; mỗi tài khoản một mã mỗi lô; nhập sai nhiều lần bị tạm chặn; cần mạng. [ASSUMPTION cho cách làm]
  - App iOS không có ô nhập mã và không link ra ngoài (App Store 3.1.1); iOS dùng Offer Codes của Apple.
FR-71 [P3] Trang quản trị (thêm 11/12/2026; Vuong chốt: số người dùng, thời lượng và tần suất dùng; cấp, thu hồi Premium; thu hồi khi gian lận): bản web, chỉ người có quyền quản trị.
  - Thống kê: Người dùng, Hộ, Người dùng mới mỗi ngày, DAU/WAU/MAU, tỷ lệ DAU/MAU, nhóm số ngày dùng trong 30 ngày, nền tảng, Premium theo nguồn; thời lượng sử dụng qua link Google Analytics (chỉ người đồng ý Analytics).
  - Người dùng: tìm theo email; tặng Premium, thu hồi quà tặng hay mã, khoá tài khoản, chặn đổi mã.
  - Mã ưu đãi (FR-70); dấu hiệu gian lận do máy chủ đánh dấu, xử lý tay, không tự thu hồi. [ASSUMPTION]
  - Không bao giờ xem dữ liệu sổ hay tên Hộ; mọi thao tác ghi nhật ký không xoá được.

### NonFunctional Requirements

Xuyên suốt (§6) — áp từ P1 trừ khi ghi khác:
- NFR-1 Offline: mọi thao tác xem, tạo, sửa Giao dịch dùng được khi mất mạng; không mất dữ liệu đã ghi khi app bị tắt trước lúc đồng bộ.
- NFR-2 Đồng bộ: khi các thiết bị đều có mạng, thay đổi hiện trên thiết bị khác trong ≤ 5 giây ở 95% trường hợp. Dữ liệu đặt ở `asia-southeast1` (Q13, đã giải). [ASSUMPTION: tài liệu gốc ghi "vài giây"]
- NFR-3 Nền tảng: Android, iOS, web (PWA) từ cùng một bộ mã; app iOS từ P3, trước đó iPhone dùng bản web (FR-21). Tính năng giống nhau, trừ: widget (chỉ app mobile), quảng cáo (chỉ app mobile), Sign in with Apple (chỉ app iOS), và giới hạn bản web ở FR-21 (kể cả nhắc ghi sổ mức cố gắng, FR-56).
- NFR-4 Chi phí: hạ tầng 0 USD ở giai đoạn gia đình; gần 0 USD tới ~1.000 người dùng hoạt động/ngày; cảnh báo khi vượt ngân sách đặt trước. Chi phí AI đo riêng theo Hộ và theo Gói; có cảnh báo và tạm tắt Trợ lý AI từ xa khi vượt ngân sách (phần AI từ P3).
- NFR-5 Mở rộng: tới 10.000 Hộ hoạt động, mỗi Hộ tới 10 Thành viên và 5.000 Giao dịch/năm, không phải thay kiến trúc. [ASSUMPTION: con số]
- NFR-6 Bảo mật: mã hoá khi truyền và khi lưu; mỗi Hộ chỉ đọc được dữ liệu của mình (FR-5); không bao giờ lưu mật khẩu ngân hàng.
- NFR-7 Đổi được backend: chuyển hạ tầng máy chủ mà Người dùng không phải đăng nhập lại, không mất dữ liệu, quay về hạ tầng cũ ngay khi lỗi (cách làm ở addendum).
- NFR-8 Quan sát: ghi crash, số liệu sử dụng ẩn danh, cảnh báo chi phí. Số liệu sử dụng không chứa số tiền, ghi chú, tên Tài khoản tiền hay Danh mục.
- NFR-9 Sao lưu: sao lưu định kỳ ở máy chủ, Người dùng không tự sao lưu; mất dữ liệu tối đa 24 giờ khi khôi phục từ sao lưu. [ASSUMPTION: RPO] (AD-16: sao lưu hằng ngày giữ 14 ngày, PITR 7 ngày — §12 Q7.)
- NFR-10 Độ ổn định: tỷ lệ phiên không crash ≥ 99,5%. [ASSUMPTION]
- NFR-11 Khả năng tiếp cận: hỗ trợ cỡ chữ hệ thống và trình đọc màn hình ở luồng ghi Giao dịch và xem báo cáo; cỡ chữ hệ thống tới 200% không vỡ luồng ghi. [ASSUMPTION] App có cài đặt "Cỡ chữ" riêng (100–200%, mặc định theo hệ thống trên app native) vì Safari iPhone không truyền cỡ chữ hệ thống cho bản web (chủ sản phẩm 25/11/2026).
- NFR-12 Thời gian: ngày giờ lưu theo UTC, hiển thị theo múi giờ thiết bị. Mốc theo ngày của hệ thống (đặt lại Lượt AI FR-40, huỷ Giao dịch đề xuất FR-39) dùng giờ Việt Nam.

Riêng Trợ lý AI (§4.13) — P3:
- NFR-AI-1 [P3]: thời gian từ gửi tới nhận Giao dịch đề xuất ≤ 5 giây với tin nhắn, ≤ 10 giây với ảnh, ở 90% trường hợp. [ASSUMPTION]
- NFR-AI-2 [P3]: đo và cảnh báo chi phí AI theo NFR-4 (đo theo Hộ và Gói, tạm tắt từ xa).
- Ngoài phạm vi bản đầu: hỏi đáp chi tiêu, tư vấn tài chính [ASSUMPTION — Q9]; nhắn giọng nói; Trợ lý AI tự ghi không cần xác nhận.

Riêng ngôn ngữ và định dạng (§4.14):
- NFR-L10N-1 [P1]: thêm ngôn ngữ mới chỉ cần thêm bản dịch, không sửa/phát hành lại logic tính năng; không chữ hiển thị nào viết cứng trong mã.
- NFR-L10N-2 [P1]: giao diện chịu được chữ dài hơn tiếng Việt ~40% mà không vỡ bố cục. [ASSUMPTION]
- NFR-L10N-3 [P2 trở đi; P1 chỉ yêu cầu tiếng Việt]: từ P2 mọi tính năng ra mắt phải đủ hai ngôn ngữ, không phát hành màn hình chỉ một ngôn ngữ; ở P1 chỉ bắt buộc tiếng Việt hoàn chỉnh (FR-43). [ASSUMPTION]
- Ngoài phạm vi bản đầu: ngôn ngữ phải sang trái; ngôn ngữ thứ ba (Q11).

#### Compliance Requirements (CR)

Căn cứ: Luật Bảo vệ dữ liệu cá nhân 91/2025/QH15 (hiệu lực 01/01/2026), Nghị định 356/2025/NĐ-CP (thay NĐ 13/2023): thông tin tài khoản ngân hàng và lịch sử giao dịch là dữ liệu cá nhân nhạy cảm; lưu đám mây ngoài VN = chuyển dữ liệu ra nước ngoài. Mức phạt tới 5% doanh thu. [NOTE FOR PM] cần chuyên gia pháp lý xác nhận CR-6…CR-9 trước beta công khai.

| Mã | Yêu cầu | Hạn |
| --- | --- | --- |
| CR-1 | Màn hình đồng ý xử lý dữ liệu khi đăng ký, nêu rõ dữ liệu nhạy cảm và mục đích; rút lại được (xử lý như yêu cầu xoá tài khoản, FR-31); lưu bằng chứng đồng ý (ai, lúc nào, phiên bản điều khoản). | P1 |
| CR-2 | Chính sách bảo mật công khai trên website (FR-48; bắt buộc với Google Play, App Store, AdMob). Màn đồng ý và chính sách có bản tiếng Việt và tiếng Anh; khác nhau thì bản tiếng Việt có giá trị. [ASSUMPTION] | Bản tối thiểu tiếng Việt: P1, trước lần đầu lên Google Play. Bản đầy đủ song ngữ trên website: P2 |
| CR-3 | Xuất dữ liệu Người dùng được xem, gồm toàn bộ dữ liệu của chính họ kể cả Quỹ riêng (FR-31); xoá toàn bộ dữ liệu của Người dùng hoặc cả Hộ (FR-31). | P1 |
| CR-4 | Quảng cáo không cá nhân hoá; không chia sẻ dữ liệu chi tiêu cho mạng quảng cáo (FR-35). | P3 |
| CR-5 | Nhật ký thao tác quản trị (thao tác của Chủ sản phẩm và đội vận hành trên dữ liệu người dùng) [ASSUMPTION: phạm vi]; quy trình xử lý và thông báo khi lộ lọt dữ liệu. | P2 |
| CR-6 | Hồ sơ DPIA và hồ sơ đánh giá chuyển dữ liệu ra nước ngoài, gửi cơ quan có thẩm quyền; nêu vùng đặt dữ liệu (Q13: asia-southeast1). | Trước beta công khai (P2) [ASSUMPTION] |
| CR-7 | Chỉ định người phụ trách bảo vệ dữ liệu cá nhân. | Trước beta công khai (P2) [ASSUMPTION] |
| CR-8 | Dữ liệu Thành viên trẻ em (FR-47): Lời mời cần đồng ý của cha mẹ/người giám hộ theo luật, lưu bằng chứng; khi có quảng cáo, Thành viên trẻ em không thấy quảng cáo. [ASSUMPTION: ngưỡng tuổi — Q12] | Đồng ý: trước beta công khai (P2). Quảng cáo: P3, cùng FR-35 |
| CR-9 | Trợ lý AI: (1) đồng ý riêng trước khi gửi dữ liệu tới nhà cung cấp AI (FR-42); (2) chỉ gửi tối thiểu: câu nhắn/ảnh, tên Danh mục, tên Tài khoản tiền người nhắn được xem (Quỹ chung và Quỹ riêng của chính họ), Mẫu giao dịch họ được xem, ánh xạ học từ thói quen (FR-41), giờ hiện tại — không gửi lịch sử Giao dịch đầy đủ, Số dư hay tên Thành viên; (3) hợp đồng cấm dùng dữ liệu để huấn luyện và cấm lưu quá thời gian xử lý; (4) nhà cung cấp AI vào hồ sơ chuyển dữ liệu ra nước ngoài (CR-6); (5) lịch sử trò chuyện tự xoá sau 30 ngày [ASSUMPTION: thời hạn 30 ngày]. | P3 |
| CR-10 | Yêu cầu xoá tài khoản của Google Play (FR-31): xoá trong app và qua link web không cần cài app; link khai báo ở mục An toàn dữ liệu; xoá thật, không chỉ vô hiệu hoá; dữ liệu giữ lại và thời hạn nêu trong chính sách bảo mật. App Store tương tự khi lên iOS. | Trước lần đầu phát hành qua Google Play, kể cả kênh thử nghiệm (P1); App Store: P3 |
| CR-11 | Thống kê sử dụng (FR-71): app ghi ngày dùng và nền tảng, không nội dung sổ; chính sách bảo mật nêu dữ liệu, mục đích, thời hạn giữ; cơ sở xử lý: xử lý cốt lõi (Vuong chốt 11/12/2026, Q-ADM-1); mục đích (chỉ ba mục đích này): vận hành và tối ưu hạ tầng kỹ thuật theo mức sử dụng thực tế; thống kê tổng hợp để cải thiện dịch vụ; phát hiện và ngăn chặn gian lận, lạm dụng; câu chữ chính sách ở PRD CR-11. Thêm 11/12/2026. | P3 |
| CR-12 | Dữ liệu sức khoẻ của Ăn uống (FR-72, FR-73): đồng ý của Chủ hộ khi bật module, xác nhận đồng ý của người được lập hồ sơ (cha mẹ/người giám hộ với trẻ em), lưu bằng chứng (`recordConsent` mục đích `nutrition`, `nutrition_profile`); xoá hẳn được từng hồ sơ; không vào Analytics, log, báo lỗi; đoạn riêng trong chính sách bảo mật [ASSUMPTION: câu chữ, cần xác nhận pháp lý]. | Đồng ý và bằng chứng: P1 (Epic 21); đoạn chính sách: Epic 23; xác nhận pháp lý: trước beta công khai (P2) |

#### User Journeys

- UJ-1 [P1] Minh chuyển cả nhà từ Money Manager sang trong một buổi tối: đăng nhập Google → đồng ý dữ liệu → tạo Hộ, Kỳ bắt đầu ngày 5 → nhập file MM, xem trước 3 dòng lỗi, sửa ánh xạ → mời Lan (Người ghi) qua Zalo → Lan mở bản web trên iPhone thấy đúng Số dư, ghim lên màn hình chính (FR-1, FR-3, FR-4, FR-21, FR-23, FR-30, CR-1).
- UJ-2 [P1] Lan ghi tiền đi chợ dưới hầm không sóng: bản web, PIN, Mẫu "Đi chợ" từ Quỹ chung "Quỹ chi tiêu nhà", gõ `350000+42000` → 392.000 ₫, dấu "chờ đồng bộ"; xung đột sửa offline theo FR-15 (FR-2, FR-13, FR-15, FR-16, FR-20, FR-21).
- UJ-3 [P1] Minh đối chiếu cuối Kỳ trên laptop: lọc theo Techcombank, ghi Chuyển khoản có phí 3.300đ, Trả thẻ (Trả góp tủ lạnh 3/6), nạp Quỹ, báo cáo theo Danh mục/Quỹ, bảo hiểm tính là Chi, so Ngân sách, xuất CSV (FR-9, FR-13, FR-14, FR-24, FR-25, FR-26, FR-31, FR-50, FR-53).
- UJ-4 [P3] Bin vào xem miễn phí (Người xem, Thành viên trẻ em, đồng ý cha mẹ — FR-47 từ P2), bà ngoại cần ghi thì nhà mua Premium; ngoại lệ hết hạn → FR-34 (FR-4, FR-33, FR-34, FR-35, FR-47).
- UJ-5 [P1; nhắc ngày 9 từ P2] Lan không quên học phí Bin: Giao dịch định kỳ ngày 10 hằng tháng, bỏ qua riêng tháng 6, tháng 7 tự xuất hiện lại (FR-17; FR-28 từ P2).
- UJ-6 [P3] Lan ghi bằng một câu nhắn và một ảnh: "vừa mua đồ ăn sáng hết 20k" → xác nhận; hoá đơn 12 món → 1.284.000đ tách 3 Dòng tách; "Hộ còn 47/50 lượt hôm nay"; hết lượt/mất mạng → form ghi tay (FR-37…FR-41, FR-18, FR-19).
- UJ-8 [P1] Minh và Lan cùng giảm cân: bật Ăn uống (đồng ý) → nhập file Excel của gia đình, ghép hai người với hồ sơ → Hôm nay đánh dấu Đã ăn, đổi lượng, thêm món phát sinh → Đi chợ "Tối nay + Sáng·Trưa·Phụ mai", gửi qua Zalo, đánh dấu Đã mua offline, máy kia thấy → ghi cân, biểu đồ và bảng 7 tuần → Claude đề xuất thực đơn 3 ngày, xem trước rồi Áp dụng (FR-72…FR-79, CR-12).

### Additional Requirements

#### Starter template / khởi tạo dự án

> ⚠️ **Ảnh hưởng Epic 1 Story 1:** spine không chỉ định starter template bên thứ ba; Story 1.1 dựng khung bằng tay theo seed dưới đây.

**Spine KHÔNG chỉ định starter template hay scaffold có sẵn** (không có template bên thứ ba, không ghi cờ `flutter create`, không ghi lệnh `firebase init`, không ghi project ID cụ thể). Spine cung cấp một **seed cụ thể** để dựng khung bằng tay — đây là đầu vào cho Epic 1 Story 1:

**Nền tảng & phạm vi (frontmatter spine):** App Flutter **Android + web ở P1**, iOS ở P3; backend Firebase; hosting Cloudflare. Mô hình: Ports & Adapters (hexagonal), offline-first trên cache Firestore, một cổng ghi duy nhất (`LedgerWriter`), thao tác vượt ranh giới tin cậy qua Command phía máy chủ.

**Cây mã nguồn khởi đầu (Seed, nguyên văn):**

```text
lib/
  app/            bootstrap (Firebase, ErrorReporter, đồng ý, semantics web), DI, router, flavor
  presentation/   <feature>/ màn hình, widget, provider
  domain/         <feature>/ entities, usecases, ports
                  money/ (AD-10), period/ (AD-9), reports/ (hàm thuần AD-2, AD-11), ledger/ (port LedgerWriter, LedgerStore)
  data/
    firestore/    ledger_writer/ + outbox/ (AD-20), sync/ (AD-21), <feature>/ DTO, mapper, repository
    memory/       adapter cho test
  services/       interface: auth, error_reporter, analytics, feature_flags, notifications, widget, push
    impl/         Firebase, Crashlytics + interop web, local notifications, home_widget
  l10n/           app_vi.arb, app_en.arb
web/              service worker (vỏ app + Web Push)
functions/        TypeScript: src/commands/ (createHousehold, redeemInvite, changeRole, removeMember,
                  leaveHousehold, transferOwnership, deleteHousehold, deleteAccount, recordConsent, sendDueReminders)
firestore.rules · storage.rules · test/rules/   test Rules trên Emulator
```

**Bộ tên tính năng dùng chung trong mọi lớp (Conv):** `auth`, `household`, `accounts`, `categories`, `transactions`, `recurring`, `installments`, `budgets`, `reports`, `book`, `day_notes`, `templates`, `import_export`, `settings`, `reminders`, `widget`, `sync`, `consent`.

**Stack và phiên bản (Stack, kiểm tra 26/11/2026):**

| Thành phần | Phiên bản |
| --- | --- |
| Flutter (stable) / Dart | 3.50.1 / 3.14.0 |
| flutter_riverpod / riverpod_annotation / riverpod_generator | 3.5.0 / 4.0.8 / 4.0.10 |
| go_router | 18.1.4 |
| freezed / json_serializable | 4.0.3 / 6.15.2 |
| firebase_core / cloud_firestore / firebase_auth | 5.2.0 / 7.2.0 / 7.1.0 |
| cloud_functions / firebase_storage / firebase_remote_config | 7.1.0 / 14.1.0 / 7.1.0 |
| firebase_crashlytics (Android) / firebase_analytics / firebase_app_check | 6.1.0 / 13.1.0 / 0.5.2 |
| flutter_local_notifications / home_widget / local_auth | 23.0.4 / 0.10.0 / 3.0.2 |
| uuid / decimal / intl / very_good_analysis | 4.6.0 / 3.2.7 / 0.20.3 / 11.0.0 |
| Cloud Functions: Node.js / TypeScript | 24 / 6.0.3 |
| firebase-functions / firebase-admin | 7.4.0 / 14.5.1 |
| firebase-tools / @firebase/rules-unit-testing | 15.37.0 / 6.0.0 |

Ngoài bảng: l10n dùng ARB/gen-l10n (`flutter_localizations` + `intl`) cho `vi` + `en` (Conv, Addendum §9).

**Môi trường, vùng, project (AD-16, Seed):**
- Hai project Firebase: **`dev`** và **`prod`** (spine chỉ đặt tên vai trò, không ghi project ID thật), cả hai ở **`asia-southeast1`**, gói **Blaze**, đặt **cảnh báo ngân sách ngay khi tạo project**.
- Firestore database **`(default)`** (Storage Rules chỉ đọc được `(default)`); Functions và Storage **cùng vùng** `asia-southeast1`.
- Flavor Flutter **`dev`** và **`prod`**; bản web preview theo nhánh trỏ vào `dev`.
- Test tự động chạy trên **Firebase Emulator Suite** (Firestore, Functions, Storage, Auth theo nhu cầu); `dev` có cùng cấu trúc với prod.
- Prod: sao lưu Firestore hằng ngày giữ 14 ngày + PITR 7 ngày.
- CI: **GitHub Actions** → build web deploy lên Cloudflare Workers Static Assets; build **AAB** đẩy lên Google Play track thử nghiệm; deploy rules, functions lên Firebase (Seed – sơ đồ triển khai).
- Cloudflare: Workers Static Assets (bản web PWA, website công khai, `app-ads.txt`, trang xoá tài khoản) + Registrar + DNS + Email Routing (Seed, AD-18).
- Dịch vụ Firebase cần bật ở P1: Auth, Firestore, Cloud Functions (TS), Cloud Storage (ảnh), Remote Config, Crashlytics, Analytics, FCM (Web Push), App Check, Cloud Monitoring (Seed, AD-6, AD-17).

**Việc dựng khung mà spine yêu cầu kiểm tra ngay:** Crashlytics web SDK (đang preview) qua adapter interop **phải được kiểm tra khi dựng khung**; không dùng được thì thay bằng Sentry (AD-17).

**Quy tắc ghi đè cho khung:** không ChangeNotifier MVVM, không thư mục `ui/` (ghi đè skill `flutter-apply-architecture-best-practices`) (AD-1); provider viết bằng `@riverpod` codegen (Conv); entity bằng `freezed` (Conv); lint `very_good_analysis` (Conv).

---

#### Yêu cầu kỹ thuật từ kiến trúc

##### Kiến trúc & phân lớp

- Mã Flutter chia cấp trên theo lớp `presentation/ domain/ data/ services/ app/`; trong mỗi lớp dùng cùng bộ tên tính năng (danh sách ở trên). (Conv, AD-1)
- Hướng phụ thuộc chỉ theo sơ đồ: `presentation → domain`; `app → presentation, data, services/impl`; `data/firestore`, `data/memory → domain`; `services/impl → services (interface) → domain`. (AD-1)
- `domain/` là Dart thuần: không import Flutter, Firebase, hay biết đường dẫn dữ liệu; mọi I/O qua port do `domain/` khai báo. (Design Paradigm, AD-1)
- **Chỉ `data/` và `services/impl/` được import SDK Firebase, AdMob, RevenueCat.** Không gọi Firebase SDK trong widget. (AD-1, TQKT §7)
- `presentation/` chỉ gọi use case qua provider Riverpod; không chứa nghiệp vụ. (AD-1)
- **Chỉ use case được ghi**; mọi lần ghi dữ liệu sổ đi qua `LedgerWriter` (AD-20). (AD-1)
- Use case trả `Result<T, Failure>` (sealed); **không exception nào vượt ra khỏi `domain/`**. (AD-1, Conv)
- Mã native (widget Android, Kotlin) **không bao giờ ghi dữ liệu**; widget chỉ đọc và mở form. (AD-1, Capability Map FR-22)
- `app/` lo bootstrap (Firebase, `ErrorReporter`, đồng ý, semantics web), DI (chọn adapter), router (`go_router`), flavor. (Seed, Stack, Addendum §2)
- Mỗi Hộ đang mở có đúng một `LedgerStore` trong bộ nhớ; mọi màn hình và báo cáo đọc từ store này, **không tính năng nào tự query Firestore**. (AD-2)
- Số dư, tổng, báo cáo, Ngân sách, Carry-over, tài sản ròng, tìm kiếm, lần lặp sắp tới là **hàm thuần trong `domain/`** nhận danh sách entity, không biết nguồn dữ liệu (đặt ở `domain/reports/`). (AD-2, Seed)
- Không lưu bảng tổng hợp nào ở P1 (bỏ `monthly_summaries`); không tổng hợp phía máy chủ bằng trigger. (AD-2)
- Interface services P1: `auth`, `error_reporter`, `analytics`, `feature_flags`, `notifications`, `widget`, `push`; impl: Firebase, Crashlytics + interop web, local notifications, home_widget. `AdsService`, `BillingService` là adapter P3. (Seed, Deferred, TQKT §7)
- Có adapter `data/memory/` cho test, song song với `data/firestore/`. (AD-14, Seed)

##### Mô hình dữ liệu & đường dẫn Firestore

- Cây đường dẫn Firestore chính thức (Seed):
  - `config/app` — `min_write_schema` (chỉ máy chủ ghi)
  - `consents/{id}` — bằng chứng đồng ý (chỉ máy chủ ghi)
  - `audit_log/{id}` — nhật ký Command (chỉ máy chủ ghi)
  - `users/{uid}` — hồ sơ, ngôn ngữ, cỡ chữ, màn mở đầu, màu Thu/Chi
  - `users/{uid}/devices/{deviceId}` — token Web Push, cài đặt nhắc theo thiết bị
  - `users/{uid}/note_suggestions/{id}`
  - `households/{hid}` — tên, `owner_uid` (bản sao do Command ghi), `deleted_at`
  - `households/{hid}/server/plan` — Gói (chỉ máy chủ ghi)
  - `households/{hid}/settings/{period|display|currency}` — Chủ hộ ghi
  - `households/{hid}/members/{uid}` (AD-23); `households/{hid}/memberships/{membership_id}` — `uid`, `status` (chỉ Command ghi; Rules tra `pf:{m}`)
  - `households/{hid}/invites/{id}`
  - `households/{hid}/accounts/{id}` — Tài khoản tiền chung, kể cả Quỹ chung; `account_groups/{id}`; `categories/{id}`; `currencies/{code}` — Tiền tệ phụ + tỷ giá hiện hành
  - `households/{hid}/transactions/{id}` — Thu/Chi chung + Chuyển khoản có phía chung hoặc liên người (`pf:{membership_id}`)
  - `households/{hid}/attachments/{id}`, `history/{id}`, `recurring_rules/{id}`, `installment_plans/{id}`, `templates/{id}`, `budgets/{id}` (ID = UUID v5 `(category_id, nhãn Kỳ)`), `day_notes/{id}`
  - `households/{hid}/private/{membership_id}` — `default_receiving_fund_id`
  - `households/{hid}/private/{membership_id}/{accounts|transactions|transfer_sides|attachments|history|recurring_rules|templates}/{id}`
- Thực thể chính (ERD): USER, HOUSEHOLD, MEMBER, INVITE, ACCOUNT, ACCOUNT_GROUP, CATEGORY (cha–con), TRANSACTION (`account_id` / `to_account_id`, `fee_of` tự tham chiếu), ATTACHMENT, HISTORY, INSTALLMENT_PLAN, RECURRING_RULE, PRIVATE_FUND (theo `membership_id`), TRANSFER_SIDE, BUDGET, DAY_NOTE, CONSENT. (Seed)
- Mặc định ID là **UUID v7 do app sinh**; không dùng ID tự sinh của Firestore làm khoá. (AD-7, TQKT §8)
- Liên kết bằng **ID dạng chuỗi**, không dùng document reference. (AD-7)
- **UUID v5 xác định** chỉ dùng ở: lần lặp định kỳ `(rule_id, ngày lặp)`; dòng nhập file `(hid, nguồn, dấu vân tay dòng)`; Ngân sách `(category_id, nhãn Kỳ)`; bản ghi đi kèm `(primary_id, vai_trò)`, với mục Lịch sử sửa `vai_trò` = `history:{write_id}`. (AD-7)
- `kind` của Giao dịch chỉ có `income | expense | transfer` (sealed); không tính năng nào thêm "loại" Giao dịch mới. (AD-8)
- Điều chỉnh, phí, định kỳ, sao chép, nhập, AI là trường `origin` hoặc liên kết, **không phải `kind`**. (AD-8)
- Chuyển khoản **không có `category_id`**. **Không Giao dịch nào có trường Quỹ** (không `fund_id`; Quỹ là Tài khoản tiền). (AD-8, Addendum §3)
- Tag là mảng chuỗi trên Giao dịch; danh sách Tag là phép suy ra (không lưu riêng). (AD-8)
- Bản ghi đi kèm mang ID bản ghi chính: khoản Chi phí (`fee_of`), ảnh (`attachments`), Lịch sử sửa, kế hoạch Trả góp, `transfer_side`. (AD-8)
- Bản ghi đi kèm được ghi, sửa, xoá **cùng batch** với bản ghi chính; ngoại lệ: (a) `transfer_side` của Chuyển khoản người khác tạo — máy chủ Quỹ ghim và dọn sau; (b) kế hoạch Trả góp sửa riêng được, Lịch sử sửa của nó gắn vào `transaction_id` bản ghi chính. (AD-8)
- Tạo mới **không** sinh mục Lịch sử sửa. (AD-8)
- Tài khoản tiền là entity có `visibility: shared | private(membershipId)`; hai phía Tài khoản tiền trên Giao dịch có kiểu sealed `AccountRef = Owned(accountId) | PrivateFundOf(membershipId)`. (AD-4)
- Trả góp: **không sinh Giao dịch cho từng phần**; khoản Chi gốc ghi đủ số tiền vào ngày mua; `installment_plans` (`transaction_id`, `card_account_id`, `n`, `start_cycle`, số tiền mỗi phần, trạng thái tất toán sớm) để tính số phải trả mỗi chu kỳ sao kê và hiện x/n. (Addendum §11; spine không mâu thuẫn — ERD có INSTALLMENT_PLAN, AD-8)
- Gợi ý trường `accounts` từ addendum (spine không liệt kê, không mâu thuẫn): `type` (`cash`, `bank`, `debit_card` + `linked_account_id`, `ewallet`, `fund`, `credit_card` + `billing_account_id`/`statement_day`/`payment_day`, `overdraft`, `loan`, `savings`, `investment`, `insurance`, `real_estate`, `receivable`, `payable`), `currency`, `group_id`, `sort_order`, `include_in_totals`, `transfer_as_expense`, `deleted_at`, `archived`. **Không dùng** `fund_scope`/`owner_uid` của addendum cho Quỹ riêng — spine thay bằng `visibility` + vùng `private/{membership_id}`. (Addendum §5, §11; AD-3, AD-4)
- Quy tắc định kỳ gợi ý: `interval_unit`, `interval_n`, `display_mode` (`on_date` | `from_period_start`) + `effective_from`, `version` của spine. (Addendum §11, AD-13)
- `day_notes`: ngày, nội dung, màu, Người tạo; đồng bộ offline như Giao dịch. (Addendum §11)
- Dữ liệu chỉ của một người dùng (gợi ý ghi chú, cài đặt nhắc, thiết bị và token push, màn mở đầu, màu Thu/Chi, ngôn ngữ, cỡ chữ) nằm ở `users/{uid}/…`. (AD-3)
- Cài đặt Hộ tách thành document nhỏ `settings/{period|display|currency}`, do Chủ hộ ghi (Kỳ, ngày đầu tuần, Carry-over, bật/tắt Danh mục con, Tiền tệ phụ là cài đặt Hộ). (AD-6, Addendum §11)
- Mọi document sổ có `created_at`, `edited_at`, `deleted_at`, `server_updated_at` (và `schema_version`, `updated_by`, `write_op` theo AD-12). **Không dùng `updated_at`** (tên cũ của addendum/TQKT). (Conv, AD-12, AD-21)
- Thành viên: `members/{uid}` có `status: active | left | removed`, `membership_id`, `role`, `write_locked`, `is_child` (chỉ Command ghi); `display_name`, `accepts_private_transfers`, `private_receiving_currency` (chính Thành viên tự ghi, Rules giới hạn theo từng trường). (AD-23)
- `display_name` giữ lại sau khi rời; xoá tài khoản thì Command đổi thành "Thành viên cũ". (AD-23)
- **Vào lại Hộ luôn tạo `membership_id` mới.** (AD-23, AD-3)
- Vai trò chỉ đọc từ `members/{uid}.role`; `owner_uid` trên Hộ chỉ là bản sao do Command ghi. (AD-6)

##### Giao thức ghi/đồng bộ/offline (LedgerWriter, outbox, AD-12/20/21/22)

**LedgerWriter & outbox (AD-20)**
- Port `LedgerWriter` nằm trong `domain/ledger/`; adapter ở `data/firestore/ledger_writer/` là **nơi duy nhất** dựng DTO để ghi các collection sổ. (AD-20, Seed)
- Mỗi collection có **đúng một DTO**; DTO **giữ lại các trường nó không biết** để ghi trả nguyên vẹn (chống bản app cũ xoá trường mới). (AD-20, Conv)
- `LedgerWriter` lo: chọn vùng và đặt lại bí danh (AD-4); bản ghi đi kèm và Lịch sử sửa (AD-8); các trường của AD-12; chia batch theo giới hạn tra cứu của Rules mà **không tách bản ghi chính khỏi bản ghi đi kèm**. (AD-20)
- Mọi tính năng ghi sổ (form, sao chép, sửa hàng loạt, nhập, định kỳ, ghim, ảnh, widget) đi qua `LedgerWriter`; không mapper riêng của tính năng. (AD-20)
- Mỗi batch được ghi vào **outbox trên máy (theo Hộ)**, ngoài cache Firestore, cho tới khi được xác nhận; mỗi batch có một `write_id`. (AD-20, AD-12)
- **Firestore SDK là bên gửi và gửi lại**; outbox không gửi lại khi cache còn nguyên (kể cả sau khi tắt mở app), chỉ gửi lại khi ghi chờ của SDK đã mất (cache bị dọn, web không có persistence), với nguyên ID, `write_id`, `edited_at`. (AD-20)
- **Xác nhận:** `commit()` thành công; hoặc sau khi mở lại app, SDK hết ghi chờ và snapshot máy chủ có dấu của batch (`create` → document tồn tại; `delete` → có `deleted_at`; khác → có mục Lịch sử sửa `(primary_id, history:{write_id})` hoặc document mang đúng `write_id`). Không có dấu → bị từ chối. (AD-20)
- Batch bị từ chối được phân loại từ trạng thái máy chủ theo thứ tự: mất quyền → schema cũ → đã bị xoá → lệch giờ → bản sửa cũ hơn → không rõ lý do; không gửi lại; chuyển sang danh sách **"Không đồng bộ được"** để người dùng xem lại, sao chép hoặc xuất. (AD-20)
- Bản đã nhận nhưng bị ghi đè bởi bản sửa cùng lúc của người khác: outbox giữ biên nhận 30 ngày để phát hiện và báo bản thua (UX-DR255). (AD-20)
- Khi rời Hộ, outbox của Hộ đó được đưa cho người dùng **xuất hoặc bỏ, không âm thầm xoá**. (AD-20, AD-15)
- Bản sửa thua hoặc bị từ chối được ghi vào Lịch sử sửa thành `rejected_version`. (AD-20)
- Outbox cung cấp số thay đổi chờ đồng bộ và tuổi của thay đổi cũ nhất cho giao diện (dùng cho cảnh báo 24 giờ trên Safari iPhone, AD-18). (AD-20, AD-18)

**Giao thức ghi (AD-12)**
- Mọi lần ghi mang: `write_op ∈ {create, update, delete, restore, repin, move_out, move_in}`; `edited_at` (giờ máy); `updated_by`; `schema_version`; `write_id` (UUID v7 của batch, AD-20); `server_updated_at = serverTimestamp()` (đặt cả trong Command). (AD-12)
- Rules bắt `server_updated_at == request.time`. (AD-12)
- `create` chỉ khi document chưa có; mọi thao tác khác chỉ khi đã có. Tạo trùng một ID xác định (AD-7) bị Rules từ chối và `LedgerWriter` **coi đó là thành công**. (AD-12)
- `id`, `created_by`, `created_at`, `kind` **bất biến**, kể cả trên xác ghi. (AD-12)
- `schema_version` không lùi và không dưới `config/app.min_write_schema`. (AD-12)
- **Bản sửa có `edited_at` muộn hơn thắng** — chỉ áp cho `update`: Rules nhận `update` khi `edited_at` mới hơn bản đang lưu và không vượt `request.time` + 5 phút; máy lệch giờ > 5 phút nhận lỗi "Kiểm tra giờ trên máy". (AD-12)
- **Gửi lại đúng một lần ghi không bị coi là xung đột:** Rules nhận `update`/`delete`/`restore` khi `write_id` và `edited_at` trùng bản đang lưu. (AD-12)
- App **chỉ xoá mềm** (`deleted_at`). **Xoá thắng sửa, bất kể `edited_at`**: `delete` luôn được nhận trên document còn sống; document đã xoá chỉ nhận `restore`, trong vòng **30 ngày**, do người có quyền sửa nó. **Xoá cứng chỉ trong Command.** (AD-12)
- **Ngoại lệ `accounts`** (FR-7): Tài khoản tiền đã xoá nhận `restore` **không giới hạn thời gian**; không tác vụ dọn nào xoá cứng Tài khoản tiền, chỉ Command xoá Hộ/xoá tài khoản. (AD-12)
- Mỗi batch nằm trong giới hạn tra cứu của Rules (**tối đa 20 lần `get`/`exists`**); `LedgerWriter` chia batch theo số tra cứu, không theo mức 500 thao tác. (AD-12)
- Thay đổi schema **chỉ được thêm trường**; thay đổi phá vỡ phải nâng `min_write_schema` và `min_app_version` trước khi phát hành. (AD-12)

**Đồng bộ (AD-21)**
- Listener delta lọc theo `server_updated_at ≥ mốc` (**không bao giờ dùng `updated_at` hay `edited_at`**), rồi khử trùng theo `(id, server_updated_at)`. (AD-21)
- Chỉ đẩy mốc từ snapshot có `!isFromCache && !hasPendingWrites`. (AD-21)
- Mốc lưu cùng chỗ với cache và **đặt lại về 0 mỗi khi cache bị dọn** (AD-15). (AD-21)
- Có đối soát định kỳ theo collection (đếm hoặc băm), tự kéo lại khi lệch. (AD-21)
- `LedgerStore` nhận cả bản lạc quan từ `LedgerWriter`. Contract test bắt buộc: **"ghi offline → hiện ngay ở Sổ"**. (AD-21)
- Tác vụ nền (sinh định kỳ, ghim `pf:`, tải ảnh, dọn) chỉ chạy **sau khi listener liên quan có snapshot từ máy chủ**, dưới **một khoá cho mỗi máy** (Web Locks trên web). (AD-21)

**Cache (AD-2, AD-15)**
- Cache Firestore bật persistent và **không giới hạn kích thước trên mọi nền tảng**; ngoại lệ duy nhất: chế độ "Máy dùng chung" trên web dùng cache bộ nhớ, không ghi offline. (AD-2, AD-15)

**Đổi vùng của một Giao dịch (AD-22)**
- Sửa làm Giao dịch đổi vùng (chung ⇄ riêng): `LedgerWriter` ghi bản ở vùng đích **giữ nguyên ID** (`create` nếu chưa có, hoặc `move_in` đè lên xác ghi `moved` của chính ID đó). (AD-22)
- Bản cũ thành xác ghi **đã xoá sạch** (`write_op = move_out`; chỉ còn `id`, `moved: true`, `deleted_at`, các trường bất biến và trường AD-12); xác ghi loại này **không `restore` được**. (AD-22)
- Bản ghi đi kèm (phí, document ảnh) chuyển theo vùng đích; tệp ảnh Storage được service tải ảnh chép sang đường dẫn vùng đích rồi xoá bản cũ; trong lúc đó document ảnh ở trạng thái `pending_move`. (AD-22)
- Lịch sử sửa cũ ở lại vùng cũ; lịch sử từ lúc đổi vùng nằm ở vùng mới. (AD-22)
- Adapter khử trùng theo ID và **ưu tiên bản còn sống**. (AD-22)

##### Command phía máy chủ

- Command là callable hoặc scheduled Cloud Function viết bằng **TypeScript** (Node.js 24), tên **động từ camelCase**, đặt ở `functions/src/commands/`. (AD-5, Stack, Seed)
- Mọi Command **cần mạng**; giao diện báo "Cần mạng" (`Failure` loại cần mạng). (AD-5, Conv)
- Danh sách Command P1 và việc của từng Command (AD-5, Seed, kèm AD-3/AD-23/AD-24/AD-18):
  - `createHousehold` — tạo Hộ (Chủ hộ không tự phong qua app; `owner_uid`, `members`, `memberships` do Command ghi).
  - `redeemInvite` — dùng Lời mời để vào Hộ; mã mời ngẫu nhiên ≥ 128 bit, có hạn, giới hạn số lần thử; mỗi lần vào tạo `membership_id` mới.
  - `changeRole` — đổi Vai trò Thành viên (`members/{uid}.role`).
  - `removeMember` — xoá Thành viên khỏi Hộ; **xoá hẳn** vùng riêng của membership đó.
  - `leaveHousehold` — rời Hộ; xoá hẳn vùng riêng của membership đó.
  - `transferOwnership` — chuyển quyền Chủ hộ (chống hai Chủ hộ khi hai máy offline cùng chuyển).
  - `deleteHousehold` — xoá Hộ; đòi đăng nhập lại (`auth_time` ≤ 5 phút); chạy như job tiếp tục được.
  - `deleteAccount` — xoá tài khoản, dùng cả trong app lẫn **trang web công khai**; đòi đăng nhập lại (`auth_time` ≤ 5 phút); job tiếp tục được; thu hồi refresh token; đặt xác ghi `users/{uid}.deleted_at` (Rules từ chối mọi lần ghi của `uid` có xác ghi này); đổi `display_name` thành "Thành viên cũ"; xoá hẳn vùng riêng.
  - `recordConsent` — ghi bằng chứng đồng ý vào `consents/{id}` (AD-24).
  - `sendDueReminders` — Command chạy **theo lịch**, đọc cài đặt nhắc ở `users/{uid}/devices` và gửi **Web Push** nhắc ghi sổ cho bản web (FR-56); tần suất chốt ở story FR-56.
- Từ P2–P3 thêm Command: đồng ý của cha mẹ (CR-8, P2), Gói, thao tác bị giới hạn bởi Gói, proxy Trợ lý AI, webhook RevenueCat (P3). (AD-5, Deferred)
- **Mọi thay đổi Thành viên đi qua Command.** (AD-5)
- Command xoá: trước hết ghi xác ghi (`deleted_at` + `server_updated_at`) để máy khác thấy, **rồi mới xoá cứng**. (AD-5)
- Document job của `deleteAccount`/`deleteHousehold` chỉ máy chủ ghi. (AD-5, AD-6)
- Khi membership kết thúc (rời Hộ, bị xoá, xoá tài khoản), Command xoá hẳn vùng riêng; Chuyển khoản cũ vẫn hiện "Quỹ riêng" với người khác. (AD-3)
- Mọi Command ghi một dòng vào `audit_log` (chỉ máy chủ ghi); dòng này **không chứa số tiền hay ghi chú**. (AD-5, AD-15)
- Command đặt `server_updated_at = serverTimestamp()` như client. (AD-12)
- Command ghi log có cấu trúc; có cảnh báo Cloud Monitoring khi Command lỗi. (AD-17)
- Secret của Functions nằm trong **Secret Manager**; mỗi Function một **service account quyền tối thiểu**. (Conv)
- **Không trigger Firestore nào chứa nghiệp vụ.** (AD-5)

##### Security Rules & bảo mật

- Rules **chỉ kiểm tra vai trò, sở hữu và toàn vẹn**; không chứa nghiệp vụ. (AD-6, TQKT §9)
- "Là Thành viên" = `members/{auth.uid}` tồn tại, `status == active`, và Hộ chưa bị xoá (`households/{hid}.deleted_at` chưa đặt). (AD-6)
- Vai trò chỉ đọc từ `members/{uid}.role`; không đọc từ `owner_uid`. (AD-6)
- Document **chỉ máy chủ ghi**: `members` (trừ các trường tự ghi ở AD-23), `memberships`, `households/{hid}/server/plan` và mọi trường Gói, entitlement, `audit_log`, `consents`, `config/app`, document job. (AD-6)
- `settings/{period|display|currency}` chỉ Chủ hộ ghi. (AD-6)
- Trường tự ghi của Thành viên (`display_name`, `accepts_private_transfers`, `private_receiving_currency`) giới hạn theo từng trường. (AD-23)
- Rules kiểm chủ sở hữu: vùng riêng (`private/{membership_id}` chỉ người giữ membership đó, khi `active`), `pf:`, `users/{uid}`. (AD-6, AD-3)
- Rules kiểm các bất biến của AD-4 (tham chiếu Tài khoản tiền), AD-12 (giao thức ghi), AD-13 (lần lặp định kỳ), AD-25 (dòng nhập chỉ-cho-tạo). (AD-6)
- Rules từ chối mọi lần ghi của `uid` đã có `users/{uid}.deleted_at`. (AD-5)
- Mỗi batch ≤ 20 lần `get`/`exists` trong Rules. (AD-12)
- Storage Rules kiểm tra thành viên qua Firestore, **tối đa 2 lần đọc document mỗi rule**. (AD-19)
- Bật **App Check cho Firestore, Functions, Storage**. (AD-6)
- **Mỗi rule có test trên Emulator, chạy trong CI** (`test/rules/`, `@firebase/rules-unit-testing` 6.0.0). (AD-6, Seed, Stack)
- Không secret trong app; secret Functions trong Secret Manager. (Conv)
- Android build `--obfuscate --split-debug-info`; web build minify, giữ source map riêng (không publish). (Conv)
- Quét phụ thuộc trong CI. (Conv)
- Không lưu mật khẩu ngân hàng. (TQKT §9)

##### Quyền riêng tư Quỹ riêng (AD-3/AD-4)

- Mỗi lần vào Hộ có `membership_id` mới, lưu ở `members/{uid}` và `memberships/{membership_id}` (`uid`, `status`; chỉ Command ghi) để Rules tra `pf:{m}` ra người. (AD-3)
- Vùng riêng `households/{hid}/private/{membership_id}/…` chỉ người giữ membership đó đọc, ghi, và chỉ khi membership `active`. **Chủ hộ không có ngoại lệ.** (AD-3)
- Vùng riêng chứa: Quỹ riêng (`accounts`); Thu/Chi trong Quỹ riêng (kể cả khoản Chi phí khi nguồn là Quỹ riêng); Chuyển khoản giữa hai Quỹ riêng của **cùng** một người; `transfer_sides/{txId}`; Lịch sử sửa, Mẫu, quy tắc định kỳ, ảnh có dính Quỹ riêng; `default_receiving_fund_id`. (AD-3)
- Chuyển khoản giữa sổ chung và một Quỹ riêng, hoặc giữa Quỹ riêng của hai người khác nhau, nằm ở **sổ chung**; phía Quỹ riêng **luôn** là bí danh `pf:{membership_id}`. (AD-3)
- Thu/Chi ở sổ chung **không bao giờ mang `pf:`**. (AD-3)
- `transfer_side = {side: source|dest, fund_id, to_amount?, to_fx_to_main?}`; chỉ-cho-tạo; đổi Quỹ chỉ bằng `repin` của chủ Quỹ; khôi phục Chuyển khoản đã xoá thì `repin` lại nếu Quỹ cũ không còn. (AD-3)
- Chuyển khoản do chính chủ Quỹ tạo (ra/vào Quỹ riêng của mình) ghi `transfer_side` **cùng batch** lúc tạo. (AD-3)
- Chuyển khoản người khác tạo vào `pf:{m}` được ghim bởi **đúng một use case `PinIncomingPrivateTransfers`**, chạy sau khi cả listener sổ chung và listener vùng riêng đã có snapshot từ máy chủ; nếu tiền tệ Chuyển khoản khác tiền tệ Quỹ thì ghi `to_amount` và `to_fx_to_main`. (AD-3, AD-21)
- Quyền trên Chuyển khoản có `pf:`: chỉ người tạo sửa, xoá, khôi phục; chuyển **ra** khỏi `pf:{m}` chỉ do người giữ `m` tạo; chuyển **vào** `pf:{m}` do mọi Thành viên được ghi tạo, khi `m` đang `active` và `accepts_private_transfers = true` (Q15). (AD-3)
- Quỹ đang là Quỹ nhận mặc định **không lưu trữ được**. (AD-3)
- Khi đọc, **chỉ adapter `data/firestore/`** gộp sổ chung với vùng riêng của người đang đăng nhập và đổi `PrivateFundOf(của mình)` thành `Owned(fundId)` qua `transfer_sides`. (AD-4)
- Khi ghi, **chỉ `LedgerWriter`** chọn vùng và đặt lại bí danh cho **mọi** collection, kể cả `before/after` của Lịch sử sửa, Mẫu, định kỳ, nhập file. Màn hình không tự ghép đường dẫn. (AD-4)
- Rules từ chối mọi tham chiếu Tài khoản tiền ở sổ chung không phải ID trong `households/{hid}/accounts` hoặc `pf:{…}`. (AD-4)
- Membership kết thúc → Command xoá hẳn vùng riêng; Quỹ cũ không sống lại khi người cũ vào lại (membership mới). (AD-3, AD-23)
- Bề mặt phải kín với người khác (kiểm khi viết story): tên/số dư Quỹ riêng, Thu/Chi trong Quỹ riêng, Lịch sử sửa, chi tiết Tài khoản tiền theo ngày/tháng/năm, lần lặp sắp tới, Mẫu, gợi ý ghi chú, widget, sao chép/sửa hàng loạt, file xuất/nhập, dữ liệu gửi AI, nhắc/thông báo đẩy. (Addendum §4; spine giải bằng AD-2, AD-3, AD-4, AD-15)

##### Tiền, tỷ giá, ngày (AD-9/10/11)

- `occurred_on` (`YYYY-MM-DD`) là **nguồn sự thật** của ngày lịch, do người chọn ngày đặt. (AD-9)
- `occurred_at` (UTC) chỉ để sắp xếp, **không bao giờ dùng để suy lại `occurred_on`**; ngoại lệ duy nhất là lúc tạo bằng "bây giờ". (AD-9)
- Mọi cách gom theo ngày, tuần, Kỳ, tháng, năm, báo cáo, Ngân sách, Carry-over **chỉ dùng `occurred_on`**. Logic Kỳ đặt ở `domain/period/`. (AD-9, Seed)
- Mốc ngày hệ thống (Lượt AI, hạn huỷ đề xuất) dùng **giờ Việt Nam**. (AD-9)
- Số tiền là **số nguyên có dấu theo đơn vị nhỏ nhất** kèm mã **ISO 4217**, hoặc **mã vàng** `XAU-<CHI|LUONG|GRAM>-<UUID v7>` của một Loại vàng (AD-31); số chữ số thập phân là thuộc tính của tiền tệ (không phải cài đặt người dùng; vàng: chỉ 2, lượng 3, gram 2). **Cấm `double`.** (AD-10, AD-31, Addendum §11)
- Giá vàng và tỷ giá lấy tự động chỉ là gợi ý; tỷ giá hiện hành của Hộ chỉ đổi bằng thao tác của Chủ hộ (Áp dụng, hoặc bật Tự áp dụng — khi đó tỷ giá hiệu lực là hàm thuần `effectiveRate`, không ghi gì); Giao dịch cũ không đổi. (AD-10, AD-31)
- Tỷ giá là **chuỗi thập phân**, không bao giờ là `double`, chỉ có hai trường tên cố định: `fx_to_main` (số đơn vị lớn Tiền chính cho 1 đơn vị lớn tiền tệ Giao dịch) và `to_fx_to_main` (phía đích Chuyển khoản khác tiền tệ, kèm `to_amount`). Không dùng tên `exchange_rate` của addendum. (AD-10)
- Tỷ giá nguồn→đích **chỉ suy ra để hiển thị**, không lưu. (AD-10)
- Quy đổi **chỉ qua một hàm trong `domain/money/`**: chỉnh số mũ theo số chữ số thập phân và làm tròn **half-even** (tự viết, vì `Decimal.round` làm tròn nửa lên). (AD-10)
- Tỷ giá hiện hành của Hộ chỉ đổi bằng thao tác chủ động của Chủ hộ; tỷ giá lấy tự động (nếu có) chỉ là gợi ý. (AD-10)
- **Giá trị suy ra không bao giờ được lưu**: số dư, tổng, dư nợ, số phải trả, tài sản ròng, "chép Ngân sách Kỳ trước" luôn được tính. (AD-11)
- Cài đặt lúc tính báo cáo (FR-50 Chuyển khoản tính như Chi, FR-54 Carry-over, Kỳ, ngày đầu tuần, Danh mục con, loại trừ Điều chỉnh) và việc xoá Tài khoản tiền **không bao giờ ghi vào Giao dịch**. (AD-11)
- Việc Giao dịch hiện hay không và góp gì vào số dư do **một cặp hàm domain** `ledgerVisibility`, `balanceContribution` quyết định; mọi tính năng dùng cặp hàm này. (AD-11)
- Xoá Tài khoản tiền: Chuyển khoản có một phía là Tài khoản tiền đã xoá vẫn tính vào số dư phía còn dùng; Thu/Chi của Tài khoản tiền đã xoá bị loại khỏi sổ và báo cáo (phải nằm trong `ledgerVisibility`/`balanceContribution`). (Addendum §11, AD-11)
- Số và ngày định dạng qua `intl` theo ngôn ngữ giao diện, tách khỏi `currency`. (Conv)

##### Định kỳ (AD-13)

- Quy tắc có `effective_from` và `version`; sửa lịch chỉ áp từ `effective_from`, lần lặp đã sinh trước đó giữ nguyên. (AD-13)
- Lần lặp sinh **trên máy** với ID UUID v5 `(rule_id, ngày lặp)`, **mỗi lần lặp một batch**, chỉ sau snapshot từ máy chủ của Quy tắc và sổ; không dùng Cloud Function. (AD-13, AD-7, AD-21)
- Chỉ máy có quyền tạo đúng Giao dịch đó mới sinh (vd nguồn `pf:{m}` thì chỉ người giữ `m`). (AD-13)
- `created_by = rule.created_by`, kèm `generated_by` là người dùng trên máy đã sinh. (AD-13)
- Sinh tới hôm nay (mặc định); Quy tắc ở chế độ "hiện từ đầu Kỳ" thì sinh tới cuối Kỳ hiện tại. (AD-13)
- "Bỏ qua một lần" = tạo trước **xác ghi** của lần lặp đó, cùng ID, có `deleted_at`. (AD-13)
- Rules chỉ cho **tạo** lần lặp khi Quy tắc còn sống, `occurred_on ≥ effective_from`, và `rule_version` khớp. (AD-13)
- Danh sách lần lặp sắp tới là **phép suy ra** (hàm thuần), không lưu. (AD-13, AD-2)
- Tác vụ sinh chạy dưới khoá một-máy (Web Locks trên web). (AD-21)
- Quy tắc định kỳ dính Quỹ riêng nằm ở vùng riêng; chỉ thiết bị chủ Quỹ đọc và sinh. (AD-3, AD-13)

##### Ảnh (AD-19)

- Mỗi ảnh là một document đi kèm `attachments/{id}` (`transaction_id`, `status: pending_upload | uploaded`, đường dẫn), **cùng vùng với Giao dịch**; nhiều ảnh mỗi Giao dịch. (AD-19, Addendum §11)
- Lưu offline không bị chặn vì ảnh (document `pending_upload` ghi trước, tải sau). (AD-19)
- Service tải lên **chỉ ghi document `attachments`, không bao giờ ghi document Giao dịch**. (AD-19)
- Đường dẫn Storage theo vùng: `households/{hid}/attachments/…` hoặc `households/{hid}/private/{membership_id}/attachments/…`. (AD-19)
- Storage Rules kiểm thành viên qua Firestore, tối đa 2 lần đọc document mỗi rule; Storage dùng database `(default)`, cùng vùng `asia-southeast1`. (AD-19, AD-16)
- Đổi vùng: trạng thái `pending_move`, chép tệp sang vùng đích rồi xoá bản cũ (AD-22). Tải ảnh là tác vụ nền theo AD-21.
- Giới hạn dung lượng ảnh bản miễn phí: câu hỏi mở PRD Q3 (spine không chốt). (TQKT §14)

##### Nhập file & hàng loạt (AD-25)

- Nhập file và sửa hàng loạt **trên 100 Giao dịch** đều **cần mạng**. (AD-25)
- Dòng nhập có ID UUID v5 `(hid, nguồn, dấu vân tay dòng)` và **chỉ-cho-tạo**, nên nhập lại hoặc chạy tiếp sau khi dừng giữa chừng không tạo trùng. (AD-25, AD-7)
- Mọi bản ghi của một lần nhập mang `import_batch_id` để **hoàn tác**. (AD-25)
- Chia batch theo `LedgerWriter` (AD-20), giới hạn tra cứu Rules (AD-12). (AD-25)
- File xuất/nhập (Excel, CSV, JSON, PDF) tạo và đọc **trên máy**, chỉ từ dữ liệu người đó đọc được; không qua máy chủ. (AD-15)
- JSON dùng **tên trường kỹ thuật cố định** kèm `schema_version`; Excel/CSV dùng tên cột theo ngôn ngữ giao diện, file xuất và file mẫu cùng bộ cột để nhập lại được, có nhận diện phiên bản mẫu. (AD-15, Addendum §5, §11)
- Nhập từ Money Manager: file xuất thật (06/12/2026) có một dòng `Transfer-Out` cho mỗi Chuyển khoản (không có gì để ghép), không có phí, số âm, dấu Trả góp hay thông tin Tài khoản tiền; định dạng ở `docs/money-manager-export-format.md`. (Addendum §11)
- Nhập file sao lưu Money Manager `.mmbak` (Story 9.5): SQLite mở chỉ-đọc trên máy, không bao giờ tải lên; bộ đọc `sqlite3` chỉ ở `lib/data/import_export/`, ánh xạ là hàm thuần ở `domain/`; ID UUID v5 `(hid, nguồn, bảng, uid Money Manager)`; định dạng ở `docs/money-manager-backup-format.md`. (AD-7, AD-15, AD-25)
- Thư viện Excel chọn trong story FR-30/FR-31/FR-57 (package `excel` không cập nhật từ 8/2024). (Deferred)

##### Đồng ý & nhật ký (AD-24)

- Đồng ý ghi **qua Command `recordConsent`** vào `consents/{id}` (collection gốc, chỉ máy chủ ghi); nội dung: `uid`, `purpose`, `policy_version`, `locale`, `accepted`, giờ máy chủ, nền tảng, phiên bản app. (AD-24)
- **Mỗi mục đích một bản ghi**: xử lý cốt lõi (bắt buộc), Analytics, báo lỗi, AI (P3), đồng ý của cha mẹ (P2). (AD-24)
- Rút lại đồng ý là **một bản ghi mới** (không sửa bản cũ). (AD-24)
- Phiên bản điều khoản tăng → use case **chặn ghi** cho tới khi người dùng đồng ý lại (`Failure` "cần đồng ý lại"). (AD-24, Conv)
- Analytics và báo lỗi chỉ bật sau khi có bản ghi đồng ý của mục đích tương ứng. (AD-17, AD-24)
- AdMob (P3) chỉ bật sau đồng ý. (Deferred, AD-24)
- `audit_log` theo AD-5: mỗi Command một dòng, không số tiền/ghi chú. (AD-24, AD-5)
- Bootstrap app gồm bước đồng ý. (Seed)
- Thời hạn giữ bằng chứng đồng ý sau khi xoá tài khoản và quy trình báo lộ lọt theo NĐ 356: câu hỏi mở pháp lý, **chốt trước phát hành P1**. (Deferred)

##### Môi trường, triển khai, sao lưu, hosting (AD-16, Cloudflare)

- Hai project Firebase `dev` và `prod`, đều `asia-southeast1`, Blaze, cảnh báo ngân sách ngay khi tạo project. (AD-16)
- Database `(default)`; Functions và Storage cùng vùng. (AD-16)
- Test tự động chạy trên Emulator Suite; không thử nghiệm trên dữ liệu thật. (AD-16)
- Flavor `dev` và `prod`; web preview theo nhánh trỏ vào `dev`. (AD-16)
- Prod: sao lưu Firestore hằng ngày giữ **14 ngày** + PITR **7 ngày** (có tính phí). (AD-16)
- Xoá tài khoản xoá dữ liệu sống ngay; dữ liệu đã xoá rời khỏi bản sao lưu trong **≤ 14 ngày**. (AD-16)
- Có quy trình khôi phục (restore sang database mới rồi đối soát) **được tập dượt trên `dev` trước khi phát hành P1**. (AD-16)
- Host web trên **Cloudflare Workers Static Assets** (không dùng Cloudflare Pages): bản web PWA, website công khai (FR-48), `app-ads.txt` (P3, ở gốc tên miền), trang xoá tài khoản công khai (gọi `deleteAccount`). (AD-18, Seed, Addendum §1)
- Cloudflare Registrar + DNS + Email Routing (chuyển email tên miền về Gmail). Tên miền phải trùng developer website khai báo trên Google Play. (Seed, Addendum §1)
- CI GitHub Actions: build web → Workers Static Assets; AAB → Google Play track thử nghiệm; deploy rules, functions → Firebase. (Seed)
- Cảnh báo Cloud Monitoring khi chi phí vượt ngân sách. (AD-17)

##### Quan sát & báo lỗi (AD-17)

- Mọi lỗi đi qua interface `ErrorReporter` (đã lọc theo AD-15), gắn **một lần ở gốc app** cho cả lỗi Flutter (`FlutterError.onError`/`PlatformDispatcher.onError`) và lỗi zone. (AD-17)
- Android: Crashlytics. Web: Crashlytics web SDK (preview) qua adapter interop — kiểm tra khi dựng khung; không dùng được thì Sentry. (AD-17)
- Analytics và báo lỗi **tắt khi khởi động** (thu thập mặc định tắt), **không thu Advertising ID**; chỉ bật sau bản ghi đồng ý tương ứng. (AD-17, AD-24)
- Thông báo đẩy, Analytics, báo cáo lỗi, `audit_log` **không chứa số tiền, ghi chú, tên Tài khoản tiền, Danh mục hay Quỹ**. (AD-15)
- Command ghi log có cấu trúc; cảnh báo Cloud Monitoring khi Command lỗi hoặc chi phí vượt ngân sách. (AD-17)

##### Runtime web/PWA (AD-18)

- Host trên Cloudflare Workers Static Assets. (AD-18)
- **Một service worker tự viết** (`web/`) lo cả cache vỏ app lẫn Web Push (gộp phần FCM), gắn phiên bản theo build; bản mới có hiệu lực ở lần mở sau; `min_app_version` buộc tải lại. (AD-18, Seed)
- Đăng nhập Google trên web bằng **popup** (không redirect). (AD-18)
- **Bật semantics ngay khi khởi động** (trình đọc màn hình không phải tự bật). (AD-18)
- Cỡ chữ trong app (100–200%) áp **một lần ở gốc app** qua `textScaler`. (AD-18)
- Tuổi của thay đổi chờ cũ nhất (đọc từ outbox) dùng cho **cảnh báo 24 giờ trên Safari iPhone**. (AD-18, AD-20)
- Lựa chọn "Máy dùng chung" khi đăng nhập web: cache bộ nhớ, không ghi offline. (AD-15)
- Tác vụ nền trên web dùng Web Locks làm khoá một-máy. (AD-21)
- Khoá app trên web: PIN mọi trình duyệt; sinh trắc học qua WebAuthn chỉ khi trình duyệt hỗ trợ. (Addendum §10; spine không mâu thuẫn)
- Web Push trên iPhone chỉ nhận khi web app đã thêm vào màn hình chính (iOS 16.4+); luồng làm quen trên iPhone nên hướng dẫn "Thêm vào màn hình chính". (Addendum §10)
- Bản web không có widget, không có quảng cáo ở P1. (Addendum §10, TQKT §10)

##### Dữ liệu trên máy & đi ra khỏi máy (AD-15) — bổ sung

- Widget, nhắc cục bộ tạo trên máy chỉ từ dữ liệu người đó đọc được. (AD-15)
- Android: `allowBackup=false` kèm `dataExtractionRules` loại trừ mọi dữ liệu app; `FLAG_SECURE` khi bật khoá app. (AD-15)
- Khoá app là **màn che, không phải mã hoá**. (AD-15)
- Khi đăng xuất, bị xoá khỏi Hộ, Hộ bị xoá hoặc xoá tài khoản: dọn cache bằng `terminate` + `clearPersistence` **sau khi outbox của các Hộ khác đã trống**; dọn kho widget, huỷ nhắc cục bộ, xoá token push của thiết bị; **không bao giờ âm thầm bỏ thay đổi chưa đồng bộ**. (AD-15)
- Nhắc ghi sổ Android là thông báo cục bộ (`flutter_local_notifications`), không cần máy chủ; web qua `sendDueReminders`. (Capability Map, Addendum §11)

##### Đổi backend (AD-14)

- Firebase Auth là nguồn danh tính lâu dài (không buộc đăng nhập lại khi đổi backend). (AD-14)
- Remote Config có `backend_provider` **theo Hộ** và `min_app_version`, đọc qua `FeatureFlags`. (AD-14, Conv)
- Thông báo chung từ OurMoney (thêm 08/12/2026): topic FCM `announcements_vi` / `announcements_en` (Android đăng ký trên máy; web qua Command `setAnnouncementTopic`), banner Home từ khoá Remote Config `announcement_*` qua `FeatureFlags`, danh sách route cho phép riêng (`/home`, `/book`, `/reports`, `/accounts`, `/plan?offering=<id>`); không Command nào gửi tin. (AD-29)
- Mọi adapter repository và `LedgerWriter` qua **cùng bộ contract test**, chạy trên `memory/` và Firestore Emulator. (AD-14)
- Đổi backend theo quy trình 6 bước (Addendum §4): dựng backend + adapter + contract test → phát hành app có cả hai adapter, nâng `min_app_version` → nạp dữ liệu giữ UUID → ghi song song, đọc Firestore, đối soát → chuyển đọc theo nhóm Hộ 5% → 50% → 100% qua cờ `backend_provider`, lỗi thì về `firestore` → tắt ghi Firestore, giữ sao lưu. (AD-14, Addendum §4)
- Không được: logic nghiệp vụ trong Rules hoặc trigger; document reference làm khoá; gọi Firestore SDK trong widget. (TQKT §11, AD-1, AD-5, AD-7)

##### Quy ước nhất quán

- File Dart `snake_case.dart`. (Conv)
- Use case là danh từ hoá động từ (`AddTransaction`), **một public `call`**. (Conv)
- Port tên `XxxRepository`; adapter `FirestoreXxxRepository` / `MemoryXxxRepository`. (Conv)
- Collection số nhiều `snake_case`; trường `snake_case`; enum lưu chuỗi `snake_case`; Command `camelCase` động từ; khoá Remote Config `snake_case`. (Conv)
- Entity **bất biến (freezed)**; **sealed** cho `kind`, `AccountRef`, trạng thái đồng bộ, `Failure`. (Conv)
- DTO và mapper **chỉ trong `data/firestore/`**, mỗi collection đúng một DTO, giữ trường lạ. (Conv, AD-20)
- Provider viết bằng `@riverpod` (codegen); mỗi Hộ một `LedgerStore`; widget đọc bằng `select` khi chỉ cần một phần. (Conv)
- `Result<T, Failure>`; `Failure` gồm: cần mạng, không đủ quyền, không tìm thấy, xung đột, bị từ chối khi đồng bộ, dữ liệu không hợp lệ, cần đồng ý lại; thông điệp lấy từ ARB theo loại. (Conv)
- ARB/gen-l10n `vi` + `en` (`lib/l10n/app_vi.arb`, `app_en.arb`); **không viết cứng chuỗi hiển thị**. (Conv, Seed)
- Số và ngày qua `intl` theo ngôn ngữ giao diện, tách khỏi `currency`. (Conv)
- Thời gian: `occurred_on` + `occurred_at` (AD-9); `created_at`, `edited_at`, `deleted_at`, `server_updated_at` trên mọi document sổ. (Conv)
- Cấu hình: tính năng, hạn mức, `backend_provider`, `min_app_version` qua `FeatureFlags` (Remote Config); `min_write_schema` ở `config/app` (Firestore, để Rules đọc được). (Conv)
- Ngôn ngữ giao diện lưu ở `users/{uid}` để đồng bộ giữa thiết bị và để máy chủ gửi push đúng ngôn ngữ. (Addendum §9, AD-3)
- Bộ Danh mục mặc định có bản theo từng ngôn ngữ; chọn theo ngôn ngữ người tạo Hộ lúc tạo, sau đó lưu như dữ liệu thường. (Addendum §9)

##### Chất lượng & CI (owner rules)

- **Lint nghiêm:** `very_good_analysis` 11.0.0 (Owner; spine đã chốt ở Conv/Stack — phương án `strict-casts/strict-inference/strict-raw-types` không cần thêm vì very_good_analysis đã bật). (Owner, Conv)
- **Bắt lỗi toàn cục về Crashlytics:** `FlutterError.onError` + `PlatformDispatcher.onError` + zone, gắn một lần ở gốc app qua `ErrorReporter`. (Owner, AD-17) — *Đối chiếu:* spine đòi thu thập **tắt khi khởi động** và chỉ gửi sau đồng ý báo lỗi; web có thể là Sentry nếu Crashlytics web không dùng được. Bắt lỗi luôn bật, gửi đi theo đồng ý.
- **Sealed Result types:** `Result<T, Failure>` sealed, không exception ra khỏi `domain/`. (Owner, AD-1, Conv — spine đã có)
- **Hiệu năng:** dùng `const` constructor; danh sách dài dùng builder (`ListView.builder`/`SliverList`); Riverpod `select` (spine đã có ở Conv); Firestore query có `limit` (Owner) — *Đối chiếu:* spine không có query theo tính năng (mọi màn đọc `LedgerStore`, AD-2; listener delta toàn collection, AD-21), nên `limit` chỉ áp cho truy vấn ngoài sổ (vd `note_suggestions`, `invites`, lịch sử); không được dùng `limit` cắt dữ liệu sổ đưa vào `LedgerStore`.
- **Responsive Material 3:** breakpoint **600 / 840 dp**; dưới 600 dùng `NavigationBar`, từ 600 dùng `NavigationRail`. (Owner — spine không nói; không mâu thuẫn)
- **Khả năng truy cập:** kiểm ở **cỡ chữ 200%** và **chiều rộng 360 px**. (Owner, Conv — spine đã có; cỡ chữ áp qua `textScaler` ở gốc, AD-18)
- **Golden test** cho component chính. (Owner, Conv — spine đã có)
- Test domain trên `memory/`; contract test chung cho adapter và `LedgerWriter` (gồm "ghi offline → hiện ngay ở Sổ"). (Conv, AD-14, AD-21)
- **Security Rules unit test trên Emulator** (`@firebase/rules-unit-testing`), mỗi rule có test, chạy trong CI; thêm rà soát bằng skill **`firebase-security-rules-auditor`**. (Owner, AD-6 — spine có test; auditor là bổ sung của owner)
- **App Check** cho Firestore, Functions, Storage. (Owner, AD-6)
- Build Android `--obfuscate --split-debug-info`; web minify, source map giữ riêng. (Owner, Conv)
- **Không secret trong app**; secret Functions ở Secret Manager. (Owner, Conv)
- **Quét phụ thuộc bằng `osv-scanner`** trong CI. (Owner; spine chỉ ghi "quét phụ thuộc trong CI" — osv-scanner là công cụ cụ thể)
- Chạy **`/security-review` trước mỗi PR**. (Owner — spine không nói)
- **CI** (GitHub Actions) chạy: `dart format --set-exit-if-changed`, `flutter analyze`, `flutter test` (gồm golden), test Rules trên Emulator; thêm lint/test cho `functions/` (TypeScript). (Owner, AD-6, Seed)

---

#### Ăn uống (AD-35, AD-36; thêm 13/12/2026)

- Dữ liệu Ăn uống **không phải dữ liệu sổ**: năm collection `nutrition_foods`, `nutrition_profiles`, `nutrition_plan_items`, `nutrition_weights`, `nutrition_shopping_ticks` ở phần chung của Hộ, cùng `settings/nutrition` (Chủ hộ ghi). Không qua `LedgerStore`, `LedgerWriter`, `ledgerVisibility`, `balanceContribution`. (AD-35)
- Cổng ghi riêng `NutritionWriter` (đủ trường AD-12, xoá mềm, `edited_at` muộn hơn thắng, không outbox, không Lịch sử sửa) và kho riêng `NutritionStore` (listener delta AD-21, tải toàn bộ, chỉ dựng khi module bật). (AD-35)
- Mọi mục tiêu, tổng, thâm hụt, bảng tuần, cân kế hoạch, danh sách đi chợ là hàm thuần trong `lib/domain/nutrition/`, có vector test chung `test/fixtures/nutrition/energy_plan_vectors.json` cho Dart và TypeScript. (AD-11, AD-35)
- ID: UUID v7; UUID v5 cho dòng nhập, dấu "Đã mua" `(hid, "nutrition:tick:" + range_key + ":" + food_id)` và món từ đề xuất AI `(proposal_id, chỉ số)`. (AD-7, AD-35, AD-36)
- Đồng ý: `recordConsent` thêm mục đích `nutrition`, `nutrition_profile`; Rules đòi `consent_id` tồn tại khi bật module và khi tạo hồ sơ. Command mới `purgeNutritionProfile`. (AD-5, AD-24, AD-35)
- MCP: `list_foods`, `list_meal_profiles`, `list_meal_plan`, `propose_meal_plan` trên máy chủ `mcp` sẵn có; đề xuất `action: meal_plan` ở vùng riêng của người nhờ AI; chỉ khi `settings/nutrition.enabled` và `ai_enabled`. (AD-26, AD-36)
- Analytics, log, báo lỗi, `audit_log`, thông báo không mang dữ liệu Ăn uống (tên món, lượng, kcal, cân nặng, chỉ số cơ thể, ghi chú, tên hồ sơ). File Excel thật của gia đình không bao giờ vào repo, fixture, log hay CI. (AD-15, AD-35)

#### Capability → Architecture Map

| Capability / Area | Nằm ở | Chi phối bởi |
| --- | --- | --- |
| Đăng nhập, khoá app (FR-1, FR-2) | `auth`, `settings`; Firebase Auth (popup trên web); `local_auth`/PIN | AD-15, AD-18 |
| Hộ, Lời mời, Vai trò, vòng đời, trẻ em (FR-3..FR-6, FR-47) | `household`; các Command Thành viên (`createHousehold`, `redeemInvite`, `changeRole`, `removeMember`, `leaveHousehold`, `transferOwnership`, `deleteHousehold`) | AD-5, AD-6, AD-23 |
| Tài khoản tiền, thẻ, vay, tài sản, Chuyển khoản tính như Chi, tiền tệ (FR-7..FR-11, FR-50) | `accounts`; `domain/money`, `domain/reports` | AD-2, AD-10, AD-11 |
| Danh mục, Quỹ chung, Quỹ riêng (FR-12, FR-13) | `categories`, `accounts`; vùng riêng | AD-3, AD-4, AD-22 |
| Ghi, sao chép, sửa hàng loạt, Lịch sử sửa, Mẫu, gợi ý ghi chú (FR-14..FR-16, FR-51, FR-52) | `transactions`, `templates`; `LedgerWriter` | AD-8, AD-12, AD-20, AD-25 |
| Định kỳ, Trả góp (FR-17, FR-53) | `recurring`, `installments` | AD-7, AD-13, AD-8 |
| Ảnh hoá đơn (FR-19) | `transactions` + service tải ảnh; Storage | AD-19 |
| Offline, đồng bộ, web (FR-20, FR-21) | `sync`; `web/` service worker | AD-2, AD-20, AD-21, AD-18 |
| Widget Android (FR-22) | `widget`; `home_widget` (chỉ đọc, mở form) | AD-1, AD-15 |
| Kỳ, báo cáo, xu hướng, Sổ, Carry-over, ghi chú ngày, Ngân sách (FR-23..FR-26, FR-54, FR-55) | `reports`, `book`, `budgets`, `day_notes` | AD-2, AD-9, AD-10, AD-11 |
| Nhắc ghi sổ (FR-56); nhắc định kỳ, cảnh báo Ngân sách (FR-28, FR-29, P2) | `reminders`; Android cục bộ, web `sendDueReminders` | AD-5, AD-15 |
| Nhập, xuất, xoá dữ liệu, khôi phục từ file (FR-30, FR-31, FR-49, FR-57) | `import_export`; `deleteAccount`, `deleteHousehold` | AD-15, AD-25, AD-5, AD-16 |
| Đồng ý, chính sách, quyền dữ liệu (CR-1..CR-10) | `consent`; `recordConsent`; website công khai (FR-48) | AD-24, AD-17, AD-16 |
| Ngôn ngữ, định dạng, cỡ chữ (FR-43..FR-45, NFR-11) | `l10n/`, `settings`, gốc app | Conventions, AD-18 |
| Cấu hình từ xa (FR-36) | `services/feature_flags` | AD-14 |
| Thông báo chung: topic FCM, banner Home, route ưu đãi (FR-61) | `announcements`; `firebase_messaging`, `services/feature_flags`, `web/` service worker, Command `setAnnouncementTopic` | AD-29, AD-5, AD-15, AD-17, AD-18 |
| Quan sát (NFR-8, NFR-10) | `services/error_reporter`, Cloud Monitoring | AD-17, AD-15 |
| Luồng làm quen (FR-32, P2), Tách Giao dịch (FR-18, P2) | `household`, `transactions` | AD-8, Deferred |
| Gói, quảng cáo, Trợ lý AI (FR-33..FR-35, FR-37..FR-42, P3) | Command + adapter `services/impl` | AD-5, AD-6, AD-24; chi tiết ở Deferred |
| Đám tiệc, Khách mời, Tiền mừng, tổng kết, Excel Đám tiệc (FR-62..FR-65) | `events`; `LedgerWriter`; `domain/events/`; `import_export` | AD-2, AD-3, AD-11, AD-15, AD-20, AD-25, AD-30 |
| Tài khoản vàng, Loại vàng, giá quy đổi, giá thị trường tự động (FR-66..FR-68) | `accounts`, `market_prices`; `domain/money/` (`marketRateToMain`, `effectiveRate`, đổi đơn vị); scheduled function `refreshMarketPrices` | AD-5, AD-6, AD-10, AD-11, AD-15, AD-31 |
| Ăn uống: hồ sơ, Thực phẩm, Thực đơn, Hôm nay, Đi chợ, cân nặng, bảng 7 tuần, nhập Excel (FR-72..FR-78) | `nutrition`; `NutritionStore`, `NutritionWriter` (không qua `LedgerStore`/`LedgerWriter`); `domain/nutrition/` (hàm thuần); `import_export` (`xlsx_reader`); `recordConsent`, `purgeNutritionProfile` | AD-5, AD-6, AD-7, AD-11, AD-12, AD-15, AD-21, AD-24, AD-25, AD-35 |
| Thực đơn từ AI qua MCP (FR-79) | `functions/src/mcp/` công cụ Ăn uống + `functions/src/nutrition/energy_plan.ts`; use case áp dụng qua `NutritionWriter` | AD-26, AD-35, AD-36 |

Spine `binds: [FR-1..FR-68, NFR-1..NFR-12, CR-1..CR-10]`.

---

#### Deferred (không làm ở P1)

| Hạng mục | Khi nào / lý do |
| --- | --- |
| Mô hình entitlement (Gói đi theo người mua), webhook RevenueCat, Command bị giới hạn bởi Gói | **P3**; khuôn đã chốt ở AD-5, AD-6. Quyết trước epic P3 |
| Trợ lý AI: nhà cung cấp, mô hình, đếm Lượt AI, lưu hội thoại | **P3**; đi qua Command proxy (AD-5). Cần đo chi phí trên bộ hoá đơn VN thật |
| Quảng cáo AdMob | **P3**; chỉ là adapter `AdsService`, chỉ bật sau đồng ý (AD-24) |
| Thư viện Excel (`.xlsx` trên máy) | Chọn **trong story FR-30/FR-31/FR-57** (P1, quyết lúc làm story); package `excel` không cập nhật từ 8/2024; AD-15, AD-25 không đổi |
| ~~Nguồn tỷ giá (chỉ nhập tay hay có gợi ý tự động)~~ | Đã chốt 08/12/2026 ở AD-31 (Epic 16): hàm máy chủ lấy giá vào ảnh chụp chung, Chủ hộ áp dụng; nguồn cụ thể chọn ở Story 16.3 sau khi kiểm điều khoản (Q-GOLD-1) |
| Lưu Dòng tách (FR-18) | **P2**; giữ AD-8 (không thêm `kind`) |
| App iOS, Sign in with Apple, widget iOS | **P3** |
| Đọc thông báo ngân hàng, Casso/SePay | **Backlog**; Giao dịch tự động vào hàng chờ, đi qua Command |
| Adapter SQLite/Drift hoặc BigQuery cho báo cáo | Chỉ khi báo cáo trên bộ nhớ không đủ (vượt NFR-5); AD-2 đã giữ đường |
| Tần suất `sendDueReminders` | Quyết **trong story FR-56**; không ảnh hưởng hợp đồng dữ liệu |
| Thời hạn giữ bằng chứng đồng ý tối thiểu sau xoá tài khoản; quy trình báo lộ lọt theo NĐ 356 | Câu hỏi mở pháp lý cho chủ sản phẩm; **chốt trước phát hành P1**; nơi lưu đã chốt ở AD-24 |
| Command đồng ý của cha mẹ (CR-8); luồng làm quen (FR-32); nhắc định kỳ, cảnh báo Ngân sách (FR-28, FR-29) | **P2** (AD-5, Capability Map) |

Ngoài ra (không phải Deferred của spine nhưng cần trước khi build): Addendum yêu cầu chủ sản phẩm kiểm tra trên Money Manager cách tính số phải trả của thẻ khi có Trả góp (FR-9) và cách hiện Chuyển khoản tính như Chi (FR-50) **trước khi build FR-9 và FR-50**; cần file mẫu xuất thật của Money Manager cho FR-30.

---

#### Ghi chú cho chia story

**Công việc xuyên suốt phải có trước story tính năng (gợi ý Epic 1 / nền tảng):**
1. Dựng khung Flutter theo cây mã nguồn khởi đầu, Stack đã ghim, flavor `dev`/`prod`, `very_good_analysis`, l10n ARB `vi`/`en`, router `go_router`, Riverpod codegen, freezed. (Seed, Conv)
2. Tạo hai project Firebase `dev`/`prod` ở `asia-southeast1`, Blaze + cảnh báo ngân sách, database `(default)`, bật App Check; cấu hình Emulator Suite. (AD-16, AD-6) — **vùng không đổi được sau khi tạo.**
3. CI GitHub Actions: format/analyze/test/golden, test Rules trên Emulator, osv-scanner, deploy web lên Cloudflare Workers Static Assets, AAB lên Play track thử nghiệm, deploy rules/functions. (Seed, Owner)
4. Bootstrap ở `app/`: `ErrorReporter` gắn ở gốc (Flutter + zone), thu thập tắt mặc định; kiểm tra Crashlytics web interop (hoặc Sentry); semantics web bật sớm; `textScaler` ở gốc. (AD-17, AD-18)
5. Khung `functions/` TypeScript (Node 24) với mẫu Command chung: auth check, `server_updated_at`, ghi `audit_log`, log có cấu trúc, service account tối thiểu, Secret Manager. (AD-5, AD-17, Conv)
6. **Harness test Security Rules** trên Emulator (`test/rules/`), chạy trong CI; mỗi rule mới phải kèm test. (AD-6)
7. Lõi domain dùng chung: `Result`/`Failure` sealed, `domain/money/` (minor units, ISO 4217, hàm quy đổi half-even), `domain/period/` (`occurred_on`, Kỳ, ngày đầu tuần), UUID v7/v5 helper, entity sealed (`kind`, `AccountRef`), cặp hàm `ledgerVisibility`/`balanceContribution`. (AD-1, AD-7, AD-8, AD-9, AD-10, AD-11)
8. `LedgerWriter` + outbox + DTO giữ trường lạ + chia batch theo ≤ 20 tra cứu + giao thức AD-12 (cả phía Rules) + danh sách "Không đồng bộ được". (AD-20, AD-12)
9. Sync: listener delta theo `server_updated_at`, mốc, đối soát, `LedgerStore` theo Hộ với bản lạc quan, khoá một-máy cho tác vụ nền; contract test "ghi offline → hiện ngay ở Sổ". (AD-21, AD-2)
10. Bộ contract test chung chạy trên `memory/` và Firestore Emulator. (AD-14)
11. Remote Config `FeatureFlags` (`backend_provider`, `min_app_version`) + `config/app.min_write_schema`. (AD-14, AD-12, Conv)
12. Đồng ý: `recordConsent` + `consents/{id}` + chặn ghi khi phiên bản điều khoản tăng — cần trước khi bật Analytics/báo lỗi và trước mọi ghi sổ (đồng ý xử lý cốt lõi là bắt buộc). (AD-24, AD-17)
13. Service worker web tự viết (cache vỏ app + Web Push, gắn phiên bản build). (AD-18)

**Thứ tự phụ thuộc giữa các AD:**
- AD-16 (project, vùng) → mọi thứ còn lại; AD-1 + Conv (khung, lớp) → mọi story mã.
- AD-6 (Rules + harness) song hành với từng collection; AD-12 (bất biến ghi) phải có trong Rules trước khi `LedgerWriter` ghi thật.
- AD-7, AD-9, AD-10, AD-11 (domain thuần) → AD-8 (hình dạng Giao dịch) → AD-20 (`LedgerWriter`) → AD-21 (sync, `LedgerStore`) → AD-2 (báo cáo thuần đọc từ store).
- AD-5 + AD-23 (Command Thành viên, `members`/`memberships`) → AD-3/AD-4 (vùng riêng, `pf:`) vì Rules cần `memberships` để tra `pf:{m}`; `createHousehold` phải có trước mọi story ghi sổ.
- AD-3/AD-4 → AD-22 (đổi vùng) và `PinIncomingPrivateTransfers`.
- AD-21 (snapshot máy chủ + khoá một-máy) → AD-13 (sinh định kỳ), ghim `pf:`, AD-19 (tải ảnh), dọn.
- AD-20 → AD-25 (nhập file, sửa hàng loạt) và AD-19 (document ảnh).
- AD-24 (`recordConsent`) → AD-17 (bật Analytics/báo lỗi) và P3 AdMob/AI.
- AD-1, AD-15 → AD-28 (lối vào ghi nhanh: widget, nhắc, thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt).
- AD-21 (`LedgerStore`) → AD-27 (giải `replaced_by` của Danh mục đã xoá một lần khi dựng entity); AD-26 (MCP) dùng cùng quy tắc giải.
- AD-15 (dọn cache khi đăng xuất/rời Hộ) phụ thuộc outbox (AD-20) và mốc sync (AD-21 đặt lại về 0).
- AD-16 quy trình khôi phục phải được tập dượt trên `dev` trước phát hành P1; câu hỏi pháp lý (Deferred) chốt trước phát hành P1.

### UX Design Requirements

UX-DR1…UX-DR103 lấy từ DESIGN.md (hình thức, token, component); UX-DR104…UX-DR406 lấy từ EXPERIENCE.md (hành vi, bề mặt S1–S40, trạng thái, luồng).

#### Từ DESIGN.md

Nguồn: `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/DESIGN.md` (status: final, updated 2026-11-25). Giá trị token nằm trong YAML frontmatter (dòng 1–853); phần thân chỉ ghi ý đồ, biến thể và điều cấm. Quy tắc chung: **spine (DESIGN.md) thắng mockup khi có mâu thuẫn**; mockup tham chiếu nằm ở `mockups/` (dòng ~855).

##### A. Design tokens

UX-DR1: **Color scheme sáng/tối (nhóm `colors`).** Triển khai 41 token màu chế độ sáng (key không hậu tố) và đúng 41 token `-dark` tương ứng. Quy tắc bắt buộc: *mọi key sáng có một cặp `-dark`; không suy ra giá trị tối bằng code* (không darken/invert/tính toán). Thành phần chỉ tham chiếu key gốc; khi Người dùng chọn chế độ tối (FR-25), mọi tham chiếu `colors.X` phải resolve sang `colors.X-dark`. Key sáng: `primary`, `on-primary`, `primary-container`, `on-primary-container`, `primary-fixed`, `on-primary-fixed-variant`, `secondary`, `income`, `expense`, `transfer`, `pending`, `pending-container`, `on-pending-container`, `surface`, `surface-container-lowest`, `surface-container-low`, `surface-container`, `surface-container-high`, `surface-container-highest`, `on-surface`, `on-surface-variant`, `outline`, `outline-variant`, `error`, `on-error`, `error-container`, `on-error-container`, `income-text`, `expense-text`, `inverse-surface`, `inverse-on-surface`, `scrim`, `chart-1`…`chart-8`, `chart-line`. Giá trị lấy nguyên từ frontmatter (ví dụ `primary` `#0F766E` / `primary-dark` `#4FD1C0`; `surface` `#FAF8FF` / `surface-dark` `#061E1C`; `surface-container-lowest-dark` `#0C2A27` là nền thẻ tối). AC kiểm được: test so sánh tập key sáng và tập key `-dark` bằng nhau; không có hex nào ngoài file token. (DESIGN frontmatter `colors`, line 11–100; §Colors "Sáng và tối", line ~875)

UX-DR2: **Vai trò ngữ nghĩa của màu thương hiệu, amber, error, inverse, scrim.** `{colors.primary}` (Jade) là màu thương hiệu duy nhất: nút chính, nút [+], chỉ báo mục đang chọn, con trỏ ô số tiền, biểu tượng nhấn mạnh, con số Còn lại dương trên Period card; không dùng tô số tiền Thu. `{colors.secondary}` = `{colors.pending}` (`#D97706` / tối `#F59E0B`) **chỉ** cho Pending sync và chỗ cần chú ý; không cho Chi, biểu đồ, trang trí, thông báo. `{colors.error}` cho lỗi nhập, lỗi thao tác, dòng bị máy chủ từ chối, luôn kèm biểu tượng `error` và chữ. `{colors.inverse-surface}` / `{colors.inverse-on-surface}` cho snackbar và nút xoá trên ảnh thu nhỏ. `{colors.scrim}` ở độ mờ 32% sau hộp thoại và bottom sheet. (DESIGN §Colors, line ~877–887)

UX-DR3: **Vai trò bề mặt và chữ.** Sáng: `{colors.surface}` là nền màn; thẻ và hàng nằm trên `{colors.surface-container-lowest}` (trắng); `surface-container-low` → `surface-container-highest` cho ô nhập, phím số, chip, vùng nhóm. Tối ("deep mossy slate"): cùng vai trò. Chữ: `{colors.on-surface}` cho tiêu đề và số tiền trung tính; `{colors.on-surface-variant}` cho chữ phụ và dòng meta. `{colors.outline-field}` cho viền ô nhập (text-field, date-time-field, amount-input; ≥ 3:1). `{colors.outline}` **chỉ** cho chi tiết phi chữ (rãnh/núm toggle tắt, viền input-chip, tay kéo sheet, nút ⇄ tắt, chấm PIN trống, gờ mặc định Ghi chú theo ngày) — không dùng cho chữ. `{colors.outline-variant}` chỉ là hairline trang trí, không bao giờ là tín hiệu trạng thái hay ranh giới. (DESIGN frontmatter line 37–38; §Colors line ~883–884)

UX-DR4: **Màu Thu/Chi do Người dùng chọn (FR-25).** `income`/`income-text`/`expense`/`expense-text` là mặc định, không phải hằng số. Chỉ cho chọn từ bộ cặp màu định sẵn; mỗi cặp phải có tông chữ đạt 4.5:1 và tông biểu tượng đạt 3:1 trên `{colors.surface-container-lowest}` và `{colors.surface}` ở **cả hai chế độ**; không cho chọn cùng một màu cho Thu và Chi. Bộ cặp cụ thể là `[ASSUMPTION]`, dựng khi làm màn S34. (DESIGN §Colors line ~873, ~893)

UX-DR5: **Typography scale (nhóm `typography`).** Một họ chữ duy nhất **Plus Jakarta Sans** (400/600/700), 13 token: `display-lg` 34/42 700 −0.02em; `display-lg-mobile` 28/36 700 −0.015em; `headline-lg` 24/32 600 −0.01em; `headline-md` 20/28 600; `headline-sm` 18/24 600; `body-lg` 16/24 400; `body-md` 14/20 400; `body-sm` 12/18 400; `label-lg` 14/20 600 0.01em; `label-md` 12/18 600 0.02em; `label-sm` 11/16 600 0.03em; `currency-display` 32/42 700 −0.02em; `currency-body` 16/22 600. Vai trò theo bảng: Display = biểu thức ô số tiền (mobile)/số lớn desktop; Headline = tiêu đề màn/kết quả ô số tiền, phím phép tính/số tiền hàng Giao dịch, nhãn nút Lưu, tiêu đề hộp thoại; Body = giá trị ô nhập/ghi chú, nội dung hộp thoại/meta, chú thích phạm vi; Label = tiêu đề hàng, nav desktop, nút/nhãn bottom-nav, chip, tiêu đề cột, tổng ngày, eyebrow, pill/tag; Currency = Còn lại của Kỳ trên Home / Số dư Tài khoản tiền. (DESIGN frontmatter line 101–173; §Typography line ~989–999)

UX-DR6: **Dấu tiếng Việt trong chữ.** `lineHeight` của `label-sm` (16px), `label-md` (18px), `currency-display` (42px) đã nâng để dấu chồng không bị cắt. Quy tắc: không khung chữ nào cắt theo chiều dọc (chiều cao tự giãn; không `overflow: hidden` / `ClipRRect` sát chữ); eyebrow viết hoa đầu câu (không ALL CAPS) ở cả tiếng Việt và tiếng Anh. AC: chuỗi kiểm tra bắt buộc ở 100% và 200% — "Ở Ễ Ậ Ỗ Ữ Ỷ", "CHUYỂN KHOẢN NỘI BỘ", "Điều chỉnh số dư", "Quỹ riêng của Lan" — không bị cắt. (DESIGN §Typography "Dấu tiếng Việt", line ~1007–1010)

UX-DR7: **Co giãn chữ tới 200% (NFR-11).** Luồng ghi Giao dịch và báo cáo chịu được cỡ chữ hệ thống 200% và chữ dài hơn bản tiếng Việt ~40%: thanh và hàng dùng `minHeight` (không `height`), cho phép xuống dòng, không cắt số tiền. Ngoại lệ có chủ đích: nhãn `bottom-nav` co tối đa 1.3×, chữ `keypad-key` co tối đa 1.5× — nhãn đầy đủ luôn có trong semantics. `label-sm` 11px **chỉ** cho pill và tag trên hàng; nhãn bottom-nav, chip, tiêu đề cột bảng dùng `label-md` 12px. (DESIGN §Typography "Co giãn chữ", line ~1012)

UX-DR8: **Spacing scale (nhóm `spacing`).** 13 token, thang 4px: `space-2xs` 2, `space-xs` 4, `space-sm` 8, `space-sm-md` 12, `space-md` 16, `space-lg` 24, `space-xl` 32, `margin` 16, `margin-tablet` 24, `margin-desktop` 32, `gutter` 16, `gutter-sm` 12, `min-touch-target` 48. `space-2xs` chỉ dùng cho đệm dọc của pill/tag. (DESIGN frontmatter line 181–194; §Layout & Spacing line ~1016)

UX-DR9: **Vùng chạm tối thiểu.** Mọi phần tử tương tác có vùng chạm ≥ `{spacing.min-touch-target}` 48dp trên điện thoại (hình hiển thị có thể nhỏ hơn, vùng chạm giãn ra); desktop với con trỏ ≥ 24×24 px (WCAG 2.5.8). (DESIGN frontmatter line 194; §Layout & Spacing line ~1016)

UX-DR10: **Bố cục responsive theo lớp kích thước cửa sổ Material 3** (dp/CSS px, dùng chung Android và web; hỗ trợ cả dọc và ngang, lớp tính theo bề rộng hiện tại): Compact < 600 — `top-app-bar` + `bottom-nav`, một cột, lề `margin` 16, hành động chính (Lưu, bàn phím số, [+]) trong ~40% dưới màn, `account-card` một cột (mock dựng ở 390). Medium 600–839 — khung mobile, nội dung giới hạn 680 ở giữa, lề `margin-tablet` 24, `account-card` hai cột. Expanded ≥ 840 — `sidebar-nav` 288 cố định trái, lề `margin-desktop` 32, Book là `book-table` hết chiều rộng còn lại (cột số tiền dính phải khi cuộn ngang), thẻ tóm tắt theo Tài khoản tiền xếp ngang trên bảng, `account-card` ba cột, form ghi là `record-form-panel`. (DESIGN §Layout & Spacing, line ~1018–1026)

UX-DR11: **Radius/shape (nhóm `rounded`, "roundness 8").** 6 token: `sm` 4, `DEFAULT` 8, `md` 12, `lg` 16, `xl` 24, `full` 9999. Không có góc vuông. Ánh xạ: `sm` — khung checkbox; `DEFAULT` — ô con trong thẻ, nút ‹ ›, view-switcher, snackbar, ảnh thu nhỏ; `md` — text-field, date-time-field, thẻ, hàng Giao dịch, phím số, mục sidebar, khung period-selector, carry-over-row, day-note-card, khung book-table; `lg` — ô số tiền, nút chính, khung biểu đồ; `xl` — hộp thoại, bottom sheet và picker (góc trên), ngăn form desktop; `full` — chip, pill, badge, tag, nút [+], household-switcher, role-chip, nút ⇄, chỉ báo bottom-nav, icon tròn Danh mục. (DESIGN frontmatter line 174–180; §Shapes line ~1043–1052)

UX-DR12: **Elevation (nhóm `elevation`, nhóm mở rộng ngoài spec gốc).** 7 token sáng + 7 cặp `-dark` (cùng quy tắc twin như colors): `level-0` none; `level-1`; `level-1-row`; `bar-top`; `bar-bottom`; `level-2`; `level-3` (giá trị box-shadow nguyên văn trong frontmatter, sáng pha sắc ngọc bích). Tối: `level-0/1/1-row/bar-top/bar-bottom-dark` = none (phân tầng bằng tông bề mặt), `level-2-dark` `0 8px 24px rgba(0,0,0,0.48)`, `level-3-dark` `0 12px 32px rgba(0,0,0,0.56)`. Ánh xạ: level-1 — summary-card, account-card, template-chip, chart-frame, book-table; level-1-row — transaction-row; bar-top — top-app-bar, sidebar-nav; bar-bottom — bottom-nav; level-2 — fab-record, nút Lưu, bottom-sheet, snackbar, note-suggestion, batch-action-bar; level-3 — confirm-dialog, record-form-panel. (DESIGN frontmatter line 195–211; §Elevation & Depth line ~1028–1039)

UX-DR13: **Thanh trong mờ, trạng thái nhấn và chuyển động giảm.** Thanh trên 85% / thanh dưới 90% độ mờ + blur 24px; khi hệ điều hành bật "Giảm độ trong suốt" hoặc tương phản cao, cả hai thành nền `{colors.surface}` đặc. Trạng thái nhấn: thu nhỏ nhẹ 0.95–0.98 và giảm bóng; tắt thu nhỏ khi bật giảm chuyển động. (DESIGN §Elevation & Depth, line ~1041)

##### B. Độ tương phản

UX-DR14: **Ngưỡng tương phản WCAG 2.x.** Chữ thường 4.5:1; chữ lớn (≥ 24px, hoặc ≥ 18.66px đậm) và thành phần không phải chữ 3:1. Số tiền trong hàng Giao dịch (`headline-sm` 18px đậm) **dưới** ngưỡng chữ lớn → áp 4.5:1. Tỷ lệ tính theo công thức độ chói tương đối WCAG 2.x, làm tròn 2 chữ số. (DESIGN §Độ tương phản, line ~896–898)

UX-DR15: **Các cặp tương phản bắt buộc pass — chế độ sáng** (test tự động được): income-text/trắng 5.48, /surface 5.21, /surface-container-low 4.97, /surface-container 4.72 (≥4.5); expense-text/trắng 6.29, /surface 5.97, /surface-container-low 5.70 (≥4.5); expense/trắng 3.67 (≥3); pending/trắng 3.19 (≥3); on-pending-container/pending-container 6.37; on-surface-variant/surface 8.86, /trắng 9.34; outline/trắng 4.50, /surface 4.27 (≥3); primary/surface-container 4.71, primary/surface 5.20 (≥3); on-primary/primary 5.47; primary/trắng 5.47 (Còn lại trên Period card); on-primary-container/primary-container 4.56 (pass sát ngưỡng, xem O-4); on-surface/surface 16.29; surface/primary 5.20 (vòng trong focus-ring); error/trắng 6.46; on-error-container/error-container 7.24; inverse-on-surface/inverse-surface 11.62 `[ASSUMPTION]`; on-surface/surface-container-highest 13.30; on-surface-variant/surface-container-high 7.61. (DESIGN §Độ tương phản bảng sáng, line ~900–933)

UX-DR16: **Các cặp tương phản bắt buộc pass — chế độ tối:** income-text-dark trên surface-dark 11.38, lowest-dark 10.01, low-dark 10.53, container-dark 8.33; expense-text-dark trên surface-dark 9.18, lowest-dark 8.07, low-dark 8.49; income-dark/lowest-dark 7.94, /high-dark 5.73; expense-dark/lowest-dark 5.67, /high-dark 4.09; pending-dark/lowest-dark 7.11, /pending-container-dark 6.43; on-pending-container-dark/pending-container-dark 9.58; on-surface-variant-dark/surface-dark 9.20, /lowest-dark 8.09; outline-dark/lowest-dark 4.96; primary-dark/container-dark 6.78, /surface-dark 9.27; on-primary-dark/primary-dark 7.69; primary-dark/lowest-dark 8.15; on-primary-container-dark/primary-container-dark 7.78; on-surface-dark/surface-dark 15.02; surface-dark/primary-dark 9.27; error-dark/lowest-dark 8.99; on-error-container-dark/error-container-dark 7.24; inverse-on-surface-dark/inverse-surface-dark 11.83; on-surface-dark/highest-dark 8.22; on-surface-variant-dark/high-dark 5.84. Các cặp có token `[ASSUMPTION]` phải được đo lại trên bản dựng tối đầu tiên. (DESIGN §Độ tương phản bảng tối, line ~935–967)

UX-DR17: **Giới hạn tương phản đã chấp nhận và biện pháp bù — màu không bao giờ là tín hiệu duy nhất.** Sáng: biểu tượng Thu `income`/trắng 2.54 và /surface-container-high 2.07, biểu tượng Chi trên vòng tròn trung tính 2.99, biểu tượng `pending` trong pill 2.86 — đều FAIL có chủ đích. Bắt buộc bù: mọi số tiền và mọi tổng có dấu `+`/`−` hoặc nhãn; biểu tượng có hình riêng; Chuyển khoản có "→" và tag; hoàn tiền có tag "Hoàn"; Pending sync luôn có chữ; trạng thái chọn có chỉ báo hình dạng. `income-text` và `expense-text` có độ chói gần bằng nhau (1.15:1) → với người mù màu đỏ–lục, dấu và nhãn là tín hiệu chính. (DESIGN §Colors "Quy tắc màu", line ~891–892; bảng sáng line ~911–916)

UX-DR18: **Trạng thái chọn không chỉ bằng màu.** view-switcher, segmented-tabs, type-selector, bottom-nav dùng nền `{colors.primary}` đạt ≥ 3:1 so với rãnh/nền **và** chữ đậm hoặc biểu tượng tô đặc; cấm chỉ đổi màu chữ hay nền nhạt. (DESIGN §Colors line ~894; §Do's and Don'ts line ~1160)

##### C. Bảng màu biểu đồ (V1 "Rực rỡ, không cam")

UX-DR19: **Token bảng màu biểu đồ V1 theo thứ tự Danh mục cố định**, mỗi màu có cặp `-dark`, không có cam/amber; tỷ lệ đo trên nền thẻ `surface-container-lowest` (sáng `#FFFFFF`, tối `#0C2A27`): 1 Ăn uống `chart-1` `#6D28D9` / `#8B5CF6`; 2 Nhà cửa `chart-2` `#38BDF8` / `#BAE6FD`; 3 Giáo dục `chart-3` `#2563EB` / `#3B82F6`; 4 Đi lại `chart-4` `#84CC16` / `#BEF264`; 5 Chăm sóc cá nhân `chart-5` `#0891B2` / `#22D3EE`; 6 Sức khoẻ `chart-6` `#312E81` / `#6366F1`; 7 Giải trí `chart-7` `#C026D3` / `#F0ABFC`; 8 Khác `chart-8` `#DB2777` / `#EC4899`; đường xu hướng/tham chiếu/tổng tài sản/tổng nợ `chart-line` `#1E1B4B` / `#F5F3FF`. (DESIGN frontmatter line 48–58, 92–100; §Bảng màu biểu đồ line ~969–983) **[Sửa 01/01/2027]** Từ Story 24.17: bảng màu V2 "Đá quý" và sắc nhạt thay vân chéo (DESIGN › Bảng màu biểu đồ).

UX-DR20: **Quy tắc gán màu Danh mục** `[ASSUMPTION]`: tám Danh mục mặc định nhận `chart-1`…`chart-8` theo thứ tự trên; Danh mục thứ 9 trở đi và Danh mục do Người dùng tạo lấy màu xoay vòng `chart-1`, `chart-2`, … **bỏ qua `chart-8`**, đồng thời phủ vân chéo `repeatPattern` (45deg, sọc 2px màu `surface-container-lowest` mỗi 6px) trên cả lát lẫn dấu chú giải; **"Khác" luôn `chart-8`**; Danh mục "Phí" (FR-14) và mỗi dòng Chuyển khoản tính như Chi (FR-50, một dòng riêng mang tên Tài khoản tiền đích) theo quy tắc thứ 9 trở đi. Màu theo Danh mục, không theo thứ hạng số tiền, để giữ màu ổn định giữa các Kỳ. (DESIGN §Bảng màu biểu đồ line ~985; frontmatter `chart-frame.repeatPattern` line 796) **[Sửa 01/01/2027]** Từ Story 24.17: bảng màu V2 "Đá quý" và sắc nhạt thay vân chéo (DESIGN › Bảng màu biểu đồ).

UX-DR21: **Màu chuỗi Thu/Chi và vượt Ngân sách trong biểu đồ.** Cột Thu/Chi giữ `{colors.income}` / `{colors.expense}` (không dùng màu chart-n); vượt Ngân sách = `{colors.expense}` kèm chữ "Vượt <số tiền>" bằng `{colors.expense-text}`. (DESIGN §Bảng màu biểu đồ line ~986)

UX-DR22: **Bù giới hạn tương phản sáng của `chart-2` (2.14:1) và `chart-4` (1.98:1).** Phân đoạn kề nhau cách khe 2px màu nền thẻ (`segmentGapColor`); chú giải **luôn** có dấu + tên Danh mục + số tiền (+ %); có dòng tóm tắt bằng chữ và nút "Xem dạng bảng". Chế độ tối: mọi màu ≥ 3:1 trên nền thẻ. (DESIGN §Bảng màu biểu đồ line ~987) **[Sửa 01/01/2027]** Từ Story 24.17: bảng màu V2 "Đá quý" và sắc nhạt thay vân chéo (DESIGN › Bảng màu biểu đồ).

##### D. Hiển thị số tiền

UX-DR23: **Màu số tiền dạng chữ.** Mọi số tiền Thu dạng chữ dùng `{colors.income-text}` (`#047857` / tối `#6EE7B7`) có dấu `+`, kể cả hoàn tiền (Chi âm, luôn kèm tag "Hoàn"). Mọi số tiền Chi dạng chữ dùng `{colors.expense-text}` (`#BE123C` / tối `#FDA4AF`) có dấu `−`, và `expense-text` cũng dùng cho **mọi số âm** (Còn lại âm, Số dư âm, tổng nhóm âm, tổng âm — quyết định 25/11/2026). `{colors.income}` / `{colors.expense}` chỉ cho biểu tượng, chấm, nền tint. Cấm `{colors.error}` cho Chi; cấm jade cho số tiền Thu. (DESIGN §Colors line ~877–880, ~890)

UX-DR24: **Hiển thị Chuyển khoản nội bộ.** `{colors.transfer}` trung tính (= `on-surface`), không màu Thu/Chi, không dấu, ghi dạng "Techcombank → MoMo". Không vào tổng Thu/Chi, **trừ** Chuyển khoản tính như Chi (FR-50): dòng vẫn trung tính, thêm `row-tag` "Tính như Chi", số tiền được tính vào tổng Chi. Phí chuyển khoản là Chi (FR-14), hiện bằng `{colors.expense-text}` trên dòng phụ. (DESIGN §Colors line ~881; §Do's and Don'ts line ~1158)

UX-DR25: **Chữ số bằng chiều rộng.** Mọi số tiền dùng tabular figures (`FontFeature.tabularFigures()`); các thành phần có số đều khai báo `numerals: tabular-nums` (transaction-row, day-group-header, amount-input, account-group-header, book-table, carry-over-row, calendar-cell, period-row). (DESIGN §Typography "Số tiền" line ~1002; frontmatter các component)

UX-DR26: **Định dạng tiền theo Ngôn ngữ giao diện (FR-45), không theo Tiền chính.** Tiếng Việt `20.000 ₫` (khoảng trắng không ngắt trước `₫`); tiếng Anh `₫20,000`; tiền tệ có phần lẻ hiện đủ số chữ số của tiền tệ đó (`1.500,50 US$`). Không viết cứng định dạng hay nhãn theo một ngôn ngữ trong thiết kế. (DESIGN §Typography "Số tiền" line ~1003, ~1005)

UX-DR27: **Quy tắc dấu số tiền.** Thu `+`; Chi `−` (U+2212, không dùng gạch nối `-`); Chuyển khoản không dấu; hoàn tiền `+` kèm tag "Hoàn". Dấu là hình hiển thị; cách đọc cho trình đọc màn hình theo EXPERIENCE.md › Accessibility Floor › Đọc số tiền. (DESIGN §Typography "Số tiền" line ~1004)

##### E. Components

UX-DR28: **Icon set.** Material Symbols Rounded (`material_symbols_icons`), weight 300, fill 0; fill 1 chỉ cho trạng thái đang chọn; không dùng `Icons.*` của Flutter; icon Danh mục là ngoại lệ (UX-DR407). (DESIGN §Components "Nền chung"; Sprint Change Proposal 05/12/2026) **[Sửa 10/12/2026, Sprint Change Proposal 10/12/2026]** Glyph Symbols trên vòng tròn có màu (ô Ghi nhanh, glyph Chuyển khoản của icon Danh mục) dùng weight 400 [ASSUMPTION] (UX-DR450, UX-DR453).

UX-DR29: **focus-ring.** Mọi phần tử tương tác (hàng, hàng bảng, chip, phím số, đoạn chọn, mục nav, nút ‹ ›, ô chọn, ô nhập) hiện khi nhận tiêu điểm bàn phím: vòng trong 2px `{colors.surface}` + vòng ngoài 2px `{colors.on-surface}`, radius = radius thành phần + 4px. Phải đọc được trên nền sáng và trên phần tử nền jade (filter-chip-active, mục sidebar đang chọn, nút chính). Không thay bằng đổi màu nền. (DESIGN frontmatter line 213–218; §Components line ~1059)

UX-DR30: **button-primary.** Nền `primary`, chữ `on-primary`, `label-lg`, radius `lg`, minHeight 48, bóng `level-2`. Tối đa một nút chính mỗi màn. Biến thể nút Lưu: rộng hết, nhãn `headline-sm` kèm số tiền đã hiểu, neo trong thanh dính đáy. Disabled: nền `surface-container-high`, chữ `on-surface-variant`, bóng `level-0`; vẫn nhận tiêu điểm để đọc được lý do. (DESIGN frontmatter line 219–228; §Components line ~1061)

UX-DR31: **button-text.** Chữ `primary`, `label-lg`, radius `full`, minHeight 48, padding ngang `space-sm-md`. Dùng cho hành động phụ và nút trong hộp thoại. Biến thể phá huỷ (Xoá): `destructiveForeground` `error` kèm động từ rõ ("Xoá 3 Giao dịch"), không chỉ màu. (DESIGN frontmatter line 229–235; §Components line ~1062)

UX-DR32: **text-field.** Kiểu viền làm nhẹ (Sprint Change Proposal 07/12/2026): không nền, viền 1px `outline-field`; tiêu điểm viền 2px `primary`; lỗi viền `error` + `field-error` bên dưới. Radius `md`, minHeight 56, padding `space-sm-md space-md`; ô trống chưa có tiêu điểm: nhãn `body-lg` `on-surface-variant` nằm trong ô; có tiêu điểm hoặc có giá trị: nhãn `label-md` nổi lên viền trên (`primary` khi có tiêu điểm); gợi ý chỉ hiện khi có tiêu điểm và còn trống, không thay nhãn; ô chọn mở sheet có `chevron_right` ở cuối; giá trị `body-lg` `on-surface`; helper `body-sm` `on-surface-variant`. Dùng cho mọi ô chữ (ghi chú, tên, tìm kiếm). Biến thể Ghi chú ở S11: nhiều dòng, tối đa 3 dòng hiện. (DESIGN frontmatter line 355–370; §Components line ~1063, ~1122)

UX-DR33: **field-error.** Biểu tượng `error` 16px màu `error` + chữ lỗi `error` `body-sm`; không bao giờ chỉ đổi màu viền. (DESIGN frontmatter line 371–376; §Components line ~1064)

UX-DR34: **toggle-switch.** 52×32, radius `full`, vùng chạm 48. Tắt: rãnh `surface-container-highest` viền 2px `outline`, núm `outline`. Bật: rãnh `primary`, núm `on-primary` có dấu `check` màu `primary`. Vị trí núm + dấu check là tín hiệu không phụ thuộc màu. Disabled: độ mờ 0.38 cả rãnh lẫn núm. (DESIGN frontmatter line 579–592; §Components line ~1065)

UX-DR35: **checkbox.** 18px, viền 2px `on-surface-variant`, radius `sm`; đã chọn: nền `primary` + dấu check `on-primary`; vùng chạm 48 (desktop 24). Dùng cho chế độ chọn nhiều và cột chọn của bảng. (DESIGN frontmatter line 593–601; §Components line ~1066)

UX-DR36: **confirm-dialog.** Nền `surface-container-lowest`, radius `xl`, padding `space-lg`, maxWidth 560, bóng `level-3`, scrim `scrim` 32%; tiêu đề `headline-sm` `on-surface`, thân `body-md` `on-surface-variant`. Nội dung: tiêu đề nói việc; thân nói số lượng + hậu quả + khôi phục được không; hai `button-text` căn phải (Huỷ trước, hành động sau). Trên điện thoại rộng tối đa bề rộng màn − 2 × `margin`. (DESIGN frontmatter line 684–695; §Components line ~1067)

UX-DR37: **bottom-sheet.** Nền `surface-container-lowest`, radius `xl` (góc trên), tay nắm 32×4 `outline`, bóng `level-2`, scrim 32%. Khung chung cho picker, menu hành động, Export, bộ chọn khoảng; tiêu đề + nút "Đóng" (`button-text`) trên cùng; mục đang chọn có dấu `check` (không chỉ màu). (DESIGN frontmatter line 696–703; §Components line ~1068)

UX-DR38: **snackbar.** Nền `inverse-surface`, chữ `inverse-on-surface`, `body-md`, radius `DEFAULT`, minHeight 48, padding `space-sm-md space-md`, bóng `level-2`. Một dòng trạng thái sau thao tác (ví dụ "Đã lưu trên máy này · sẽ đồng bộ khi có mạng"); nằm trên bottom-nav / thanh Lưu; không chặn thao tác; không bao giờ là xác nhận duy nhất. (DESIGN frontmatter line 704–711; §Components line ~1069)

UX-DR39: **empty-state.** Biểu tượng 48px `on-surface-variant` + một câu tiêu đề `headline-sm` `on-surface` + một câu giải thích `body-md` `on-surface-variant` + tối đa một hành động; padding `space-xl space-md`. Không minh hoạ trang trí. (DESIGN frontmatter line 824–831; §Components line ~1070)

UX-DR40: **skeleton.** Khối `surface-container`, radius `DEFAULT`, theo đúng bố cục thật; animation pulse dừng sau 5 giây; tĩnh khi bật giảm chuyển động. (DESIGN frontmatter line 832–835; §Components line ~1071)

UX-DR41: **top-app-bar.** Nền `surface` độ mờ 0.85 + backdrop blur 24px, minHeight 64, bóng `bar-top`. Màn cấp 1: `household-switcher` + `role-chip`. Màn con (Tài khoản tiền, chi tiết thẻ, sửa Ngân sách, S11): nút quay lại (✕ ở S11) + tiêu đề `headline-sm`, không có switcher. Không có chuông thông báo. Ở cỡ chữ lớn, role-chip xuống dòng dưới switcher thay vì bị cắt. (DESIGN frontmatter line 615–620; §Components line ~1074) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: màn gốc của tab có nút ⚙ "Hộ và Cài đặt" ở cuối thanh (compact/medium), sau hành động của màn; màn con có hành động quản lý ở cuối thanh (UX-DR437, UX-DR438, UX-DR443).

UX-DR42: **household-switcher.** Capsule nền `surface-container-low`, chữ `on-surface` `label-lg`, icon `primary`, radius `full`, minHeight 48. Chỉ một cái mỗi màn; tên Hộ là dữ liệu người dùng (không dịch). (DESIGN frontmatter line 602–608; §Components line ~1075)

UX-DR43: **role-chip.** Nền `surface-container-high`, chữ `on-surface-variant` `label-md`, radius `full`, padding `space-2xs space-sm`. Chỉ đọc, không tương tác: "Chủ hộ" / "Người ghi" / "Người xem". (DESIGN frontmatter line 609–614; §Components line ~1076)

UX-DR44: **bottom-nav.** Nền `surface` độ mờ 0.9 + blur 24px, minHeight 64, item minWidth 64, icon 24, nhãn `label-md` (co tối đa 1.3×), bóng `bar-bottom`. 5 khe Home · Book · [+] · Reports · Household (nhãn tiếng Việt Trang chủ · Sổ · [+] · Báo cáo · Hộ `[ASSUMPTION — UX-Q5]`); với Người xem 4 khe (không có [+]), giãn đều. Mục đang chọn: chỉ báo viên thuốc 64×32 `primary` radius `full` phía sau icon tô đặc `on-primary` + nhãn đậm 700 `on-surface`; mục không chọn `on-surface-variant`. (DESIGN frontmatter line 621–638; §Components line ~1077) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: 5 khe Trang chủ · Sổ · [+] · Báo cáo · Tài khoản (Home · Book · [+] · Reports · Accounts), Vuong chốt 08/12/2026 (UX-DR442).

UX-DR45: **fab-record.** Nút [+] tròn 56px, icon 28, nền `primary`, chữ `on-primary`, radius `full`, bóng `level-2`, offsetY −20px — đặt ở **giữa** bottom-nav, nhô lên 20px; không đặt góc phải dưới. (DESIGN frontmatter line 236–243; §Components line ~1078)

UX-DR46: **sidebar-nav** (expanded). Rộng 288, nền `surface-container-lowest`, bóng `bar-top`; mục `label-lg` `on-surface-variant`, minHeight 48, padding `space-sm space-md`, radius `md`, hover `surface-container-low`; mục đang chọn nền `primary-container` + chữ `on-primary-container` + icon tô đặc. Đầu: tên app, household-switcher + role-chip, rồi nút "+ Ghi giao dịch" (`sidebar-record-button`, UX-DR423). Chân: "N thay đổi chờ đồng bộ" (kiểu pending-pill, ẩn khi 0) và người dùng (chữ cái đầu trong vòng tròn `surface-container-high` + tên + Vai trò). (DESIGN frontmatter line 639–651; §Components line ~1079) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: mục Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt (UX-DR443).

UX-DR47: **offline-banner.** Dải đầu nội dung, dưới top-app-bar: icon `cloud_off` + "Offline · sẽ đồng bộ khi có mạng"; nền trung tính `surface-container-highest`, chữ `on-surface` `label-lg`, minHeight 40, padding `space-sm space-md` (không amber, không bao giờ là pill amber). Biến thể `warning` (nền `error-container`, chữ `on-error-container`, icon `warning`) chỉ cho cảnh báo Giao dịch chưa đồng bộ lâu trên Safari iPhone. (DESIGN frontmatter line 712–721; §Components line ~1080, ~1112)

UX-DR48: **transaction-row.** Nền `surface-container-lowest`, radius `md`, padding `space-md`, gap `space-sm`, bóng `level-1-row`, minHeight 64. Trái: icon Danh mục 40px trong vòng tròn `surface-container-high`, màu `on-surface-variant`. Giữa: dòng 1 Danh mục hai cấp ("Ăn uống › Đi chợ") `label-lg` `on-surface` + tag/pill; dòng 2 ghi chú `body-md` `on-surface-variant` (cắt một dòng ở 100%, xuống dòng ở cỡ chữ lớn); dòng 3 meta "Tài khoản tiền • Người tạo • giờ" `body-sm` `on-surface-variant` (ngoài hôm nay, giờ thay bằng ngày). Phải: số tiền `headline-sm` 700, tabular-nums, không bao giờ bị cắt (Thu `income-text`, Chi `expense-text`, Chuyển khoản `transfer`, hoàn tiền `income-text`). Biến thể (mỗi biến thể là một AC): **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.13: hàng hai tầng trong khối `day-group`, không nền/bo/bóng riêng, minHeight 56, icon 36, padding `space-sm-md space-md`, số tiền `currency-body` 600, ghi chú cắt một dòng ở tầng 1 (UX-DR430). **[Sửa 10/12/2026, Sprint Change Proposal 10/12/2026]** Từ Story 4.20: ở chế độ tối khối `day-group` nền `surface-container`, hàng đang chọn `surface-container-high` (UX-DR451). Từ Story 4.21: icon Danh mục theo `category-icon` và cài đặt "Màu icon danh mục" (UX-DR452, UX-DR453).
  - *Chuyển khoản* — icon `swap_horiz` trên `surface-container-highest`, `transfer-tag` "Chuyển khoản nội bộ", dòng 1 "Techcombank → MoMo", số tiền trung tính không dấu, meta "Người tạo • giờ"; có phí → dòng phụ "Phí −3.300 ₫" `body-sm` `expense-text` dưới số tiền; không có dòng Chi "Phí" riêng.
  - *Tính như Chi* — như Chuyển khoản + `row-tag` "Tính như Chi".
  - *Hoàn tiền (Chi âm)* — "+25.000 ₫" `income-text` + `row-tag` "Hoàn"; Danh mục vẫn là Danh mục Chi gốc.
  - *Thu âm* — "−X ₫" `expense-text` + row-tag "Giảm thu" `[ASSUMPTION]`.
  - *Điều chỉnh* — row-tag "Điều chỉnh"; màu số tiền theo hướng chênh lệch.
  - *Sắp tới* (định kỳ, ngày tương lai) — row-tag "Sắp tới"; giữ màu số tiền.
  - *Có ảnh* — biểu tượng `photo` 16px `on-surface-variant` cạnh meta.
  - *Quỹ riêng* — với người khác ghi "Quỹ riêng của Lan" (`othersLabel`, không bao giờ tên Quỹ), ví dụ "Techcombank → Quỹ riêng của Lan".
  - *Bị máy chủ từ chối* — gờ trái 4px `error` + `field-error` dưới meta nêu lý do.
  - *Bản sửa không được giữ* — dòng thông báo `body-sm` dưới meta, icon `history`, chữ `on-surface-variant`.
  - *Đang chọn* — nền `surface-container` + `checkbox` đã tích ở đầu hàng; hàng không chọn được (Chuyển khoản có Quỹ riêng của người khác) giữ ô chọn tắt (độ mờ 0.38) + dòng lý do `body-sm` dưới meta.
  (DESIGN frontmatter line 244–273; §Components "Sổ và hàng" line ~1083–1094)

UX-DR49: **day-group-header.** (Sửa theo Sprint Change Proposal 08/12/2026, tiêu đề ngày; chi tiết ở UX-DR425.) Là heading: số ngày `headline-lg`, chip thứ, tháng.năm `body-sm` ("28 · T7 · 11.2026", hôm nay thêm "Hôm nay"); không còn chấm `primary` và dòng "Thứ Tư, 25/11/2026"; tổng ngày bên phải, thẳng cột số tiền của hàng, `label-md` tabular-nums theo thứ tự cố định Thu (`income-text`) rồi Chi (`expense-text`), mỗi số có dấu (`+5.000.000 ₫`, `−392.000 ₫`), **cả khi bằng 0** (`+0 ₫`) để vị trí không đổi. (DESIGN frontmatter line 274–281; §Components line ~1095)

UX-DR50: **carry-over-row.** Dòng đầu Kỳ "Chuyển từ Kỳ trước": nền `surface-container-low` (khác thẻ trắng của Giao dịch), radius `md`, padding `space-sm-md space-md`, icon `east`, nhãn `label-lg` `on-surface-variant`, số `headline-sm` tabular-nums có dấu theo chiều (dương `income-text`, âm `expense-text`). Không có bóng, không chạm được. (DESIGN frontmatter line 732–742; §Components line ~1096)

UX-DR51: **day-note-card.** Ghi chú theo ngày ngay dưới tiêu đề nhóm ngày: nền `surface-container-low`, radius `md`, minHeight 48, padding `space-sm-md space-md`, icon `sticky_note_2` `on-surface-variant`, nội dung `body-md` `on-surface`. Gờ trái 4px là màu Người dùng chọn, chỉ trang trí, không mang nghĩa: chọn từ `accentPalette` [`chart-1`, `chart-3`, `chart-5`, `chart-6`, `chart-7`, `chart-8`] `[ASSUMPTION]` (≥ 3:1 trên `surface-container-low`: sáng 3.34–10.36, tối 3.59–9.13; không amber); chưa chọn → `accentDefault` `outline`. (DESIGN frontmatter line 766–777; §Components line ~1097) **[Sửa 01/01/2027]** Từ Story 24.17: sáu màu này là token `note-*`, giá trị giữ nguyên.

UX-DR52: **pending-pill.** Nền `pending-container`, chữ `on-pending-container` `label-sm`, icon `sync` 12px `pending` (tĩnh, không quay), radius `full`, padding `space-2xs space-sm`; chữ "Pending sync" / "Chờ đồng bộ". Cùng kiểu cho dòng đếm "N Giao dịch chờ đồng bộ" trên Home (dòng đầu nội dung, ngay dưới `offline-banner`, không tương tác) và chân sidebar. (DESIGN frontmatter line 282–289; §Components line ~1098)

UX-DR53: **private-fund-badge.** Pill trung tính có khoá: nền `surface-container-high`, chữ `on-surface-variant` `label-sm`, icon `lock` 12px, radius `full`, padding `space-2xs space-sm`; không amber, không màu thương hiệu. Biến thể người khác (`othersLabel`): "Quỹ riêng của <tên Thành viên>" / *Lan's private fund* — **không bao giờ** tên Quỹ hay Số dư. Biến thể chủ Quỹ (`ownerLabel`): tên Quỹ ở dòng tên của thẻ/hàng + badge "Quỹ riêng" / *Private fund* thay dòng loại. (DESIGN frontmatter line 290–299; §Components line ~1099)

UX-DR54: **row-tag.** Pill trung tính không icon: nền `surface-container-high`, chữ `on-surface-variant` `label-sm`, radius `full`, padding `space-2xs space-sm`. Nhãn phụ của hàng và thẻ Tài khoản tiền: "Hoàn", "Điều chỉnh", "Tính như Chi", "Sắp tới", "Không tính vào tổng". (DESIGN frontmatter line 300–305; §Components line ~1100)

UX-DR55: **transfer-tag.** Là row-tag (cùng token) với chữ "Chuyển khoản nội bộ" / *Internal transfer* — đúng từ vựng, không viết tắt "Chuyển khoản" / "Transfer". (DESIGN frontmatter line 306–311; §Components line ~1100)

UX-DR56: **calendar-cell.** Ô ngày của cách xem Lịch: minHeight 56; số ngày ở trên `label-md` `on-surface`; Thu dòng 1 (`income-text`), Chi dòng 2 (`expense-text`), `label-md` tabular-nums, vị trí cố định, có dấu; hôm nay vòng 2px `primary`; ngày ngoài Kỳ `on-surface-variant`; ngày có Ghi chú theo ngày có icon `sticky_note_2` 12px `on-surface-variant`. Cỡ chữ > 130%: chỉ hiện Chi (có dấu) + icon ghi chú; từ 175% chuyển sang danh sách tuần (EXPERIENCE.md). (DESIGN frontmatter line 743–756; §Components line ~1101)

UX-DR57: **period-row.** Một dòng của cách xem Tuần/Tháng: nền `surface-container-lowest`, radius `md`, minHeight 56; nhãn khoảng `label-lg`; ba cột Thu / Chi / Còn lại có nhãn cột (`label-md` `on-surface-variant`), số `label-lg` tabular-nums; ở cỡ chữ lớn ba cột xếp dọc. (DESIGN frontmatter line 757–765; §Components line ~1102)

UX-DR58: **book-table** (expanded). Thẻ nền `surface-container-lowest`, radius `md`, bóng `level-1`. Bố cục: chú thích bảng ("Giao dịch · Tài khoản tiền: Techcombank · 05/11 – 04/12/2026 · mới nhất trước"); hàng tiêu đề nền `surface-container-low`, tiêu đề cột `label-md` `on-surface-variant` là tiêu đề bảng thật; cột: chọn (checkbox, rộng 48) · Ngày · Loại · Danh mục · Tài khoản tiền · Ghi chú · Người tạo · Số tiền; ô `body-md`, padding `space-sm-md`, hàng minHeight 48, đường mảnh `outline-variant` 1px giữa hàng; số tiền căn phải và dính phải khi cuộn ngang, tabular-nums. Chuyển khoản: Loại "Chuyển khoản nội bộ", Danh mục "—", cột Tài khoản tiền "Techcombank → MoMo", phí là dòng phụ `body-sm` `expense-text` trong ô Số tiền. Trạng thái: `pending-pill` dưới chữ Loại; hàng vừa lưu có nhãn "Vừa thêm" (`label-md` `primary`) dưới ngày và giữ `rowFocus`, không tô nền; tiêu điểm theo **cả hàng** (focus-ring), không theo ô; hàng đang chọn nền `surface-container` + ô đã tích. Chân bảng: dải "Tổng của kết quả" (nền `surface-container-low`, `label-lg`, đường mảnh phía trên): "N Giao dịch khớp" + Thu · Chi · Còn lại + "Chọn tất cả kết quả" + chú thích phạm vi. Cấm: ô "khớp", nút "Mark all matched", nhãn "matches statement". (DESIGN frontmatter line 652–675; §Components line ~1103–1108)

UX-DR59: **batch-action-bar.** Nền `surface-container-highest`, chữ `on-surface`, số đếm `label-lg`, icon hành động 24, nhãn `label-md`, vùng chạm 48, minHeight 64, bóng `level-2`. Điện thoại: thay chỗ bottom-nav (không có [+] khi đang chọn), hai hàng — hàng 1 ✕ + "Đã chọn N", hàng 2 sáu hành động chia đều Đổi ngày · Ghi chú · Tài khoản tiền · Danh mục · Tag · Xoá, mỗi hành động icon + nhãn. Expanded: một hàng, dính trên đầu bảng. (DESIGN frontmatter line 722–731; §Components line ~1109)

UX-DR60: **Bố cục Form ghi S11 (compact).** Thanh trên cấp 2 (✕ + tiêu đề "Giao dịch mới" hoặc "Mẫu: <tên Mẫu>"); `offline-banner` khi mất mạng (trung tính); các trường **xếp dọc, mỗi trường rộng hết** (Danh mục và Tài khoản tiền không nằm cạnh nhau); thanh Lưu dính đáy ngay trên bàn phím số khi bàn phím mở. (DESIGN §Components "Form ghi (S11)", line ~1112)

UX-DR61: **type-selector.** Ba đoạn Chi / Thu / Chuyển khoản nội bộ: nền `surface-container`, đoạn chọn nền `primary` chữ `on-primary`, `label-md`, radius `full`, vùng chạm 48. (DESIGN frontmatter line 348–354; §Components line ~1113)

UX-DR62: **amount-input.** Khối có viền: nền `surface-container-low`, viền 1px `outline`, tiêu điểm viền 2px `primary`, lỗi viền `error`; radius `lg`, padding `space-md`. Ký hiệu tiền `headline-lg` `on-surface-variant`; biểu thức đang gõ (`350000+42000`) `display-lg-mobile` `on-surface`, con trỏ `primary`; dòng kết quả "= 392.000 ₫" `headline-md` tabular-nums theo màu loại (Chi `expense-text`, Thu `income-text`, Chuyển khoản `transfer`); số không phải Thu/Chi (hạn mức Ngân sách, số dư thực tế khi Điều chỉnh) dùng `on-surface` (`resultNeutral`). Đơn vị là đồng. Biểu thức dài xuống dòng; dòng kết quả không bao giờ bị cắt. Lỗi: viền `error` + `field-error` thay dòng kết quả. (DESIGN frontmatter line 312–331; §Components line ~1114)

UX-DR63: **keypad-key.** Lưới 4 cột, gap `space-sm`, bố cục `7 8 9 ÷ / 4 5 6 × / 1 2 3 − / 000 0 ⌫ +`; phím số nền `surface-container`, nhấn `surface-container-high`, chữ `on-surface` `headline-sm`, radius `md`, minHeight 48 (giãn theo chữ), glyph co tối đa 1.5×. Không có chip +10k/+50k. (DESIGN frontmatter line 332–341; §Components line ~1115)

UX-DR64: **keypad-key-operator.** Phím phép tính (÷ × − +): nền `surface-container-high`, chữ `primary` `headline-md`, radius `md`, minHeight 48. (DESIGN frontmatter line 342–347; §Components line ~1115)

UX-DR65: **picker-sheet.** Bottom sheet (compact, medium) hoặc menu thả (expanded) cho Danh mục và Tài khoản tiền: nền `surface-container-lowest`, radius `xl`, tay nắm `outline`, tiêu đề `headline-sm`, nhóm `label-md` `on-surface-variant`, hàng minHeight 56 `body-lg`, dòng phụ `body-sm` `on-surface-variant`, mục chọn icon `check` `primary`. Biến thể:
  - *Danh mục* — lưới 4 cột ô cha (minHeight 72, icon 40 trên nền `surface-container-high` + tên); ô đang chọn có huy hiệu `check` + tên đậm; chạm cha có con → danh sách con kèm hàng "Chỉ <cha>"; khi Danh mục con tắt chỉ có cấp cha; ở cỡ chữ lớn lưới thành danh sách.
  - *Tài khoản tiền* — danh sách theo nhóm, mỗi hàng tên + Số dư (Số dư âm có `−` và `expense-text`), mục đang chọn có `check`; Quỹ nằm cùng danh sách trong nhóm của nó; ở Đích, Tài khoản tiền đang là Nguồn vẫn hiện nhưng tắt.
  - *Đích Quỹ riêng của người khác* (chỉ Đích của Chuyển khoản) — nhóm cuối "Quỹ riêng của Thành viên khác", mỗi Thành viên một hàng: `lock` + "Quỹ riêng của Lan", dòng phụ "Ẩn tên Quỹ và Số dư"; không có Số dư.
  - Ô tìm (`text-field`) khi danh sách dài hơn một màn `[ASSUMPTION]`.
  (DESIGN frontmatter line 397–414; §Components line ~1116–1120)

UX-DR66: **date-time-field.** Nền `surface-container-lowest`, viền `outline`, radius `DEFAULT`, minHeight 56, icon đầu `calendar_today` `primary`, giá trị `body-lg` ("Hôm nay, 14:32"); nút ‹ › 40px `on-surface-variant` (vùng chạm 48) lùi/tiến một ngày; chạm giá trị mở bộ chọn ngày/giờ của hệ thống. (DESIGN frontmatter line 377–387; §Components line ~1121)

UX-DR67: **note-suggestion.** Danh sách gợi ý nổi ngay dưới ô Ghi chú: nền `surface-container-lowest`, bóng `level-2`, radius `DEFAULT`, hàng minHeight 48 `body-md` `on-surface`, phần khớp in đậm 700, tối đa 5 hàng. (DESIGN frontmatter line 388–396; §Components line ~1122)

UX-DR68: **input-chip.** Chip "Tag" và "Ảnh" thu gọn cạnh nhau dưới Ghi chú: nền `surface-container-low`, viền 1px `outline`, chữ `on-surface` `label-md`, icon 18 `primary`, radius `full`, minHeight 32 (vùng chạm 48), padding `space-xs space-sm-md`. Khi có giá trị: "Tag · 2", "Ảnh · 3". (DESIGN frontmatter line 423–434; §Components line ~1123)

UX-DR69: **photo-thumb.** Hàng ảnh 64px dưới chip Ảnh, radius `DEFAULT`; nút xoá tròn icon `close` trên góc (hình 24px, nền `inverse-surface`, chữ `inverse-on-surface`, vùng chạm 48); ảnh chờ tải lên có nhãn "Chờ tải" trên nền `pending-container` chữ `on-pending-container`. (DESIGN frontmatter line 435–444; §Components line ~1124)

UX-DR70: **collapsible-field.** Trường điều kiện thu gọn: Trả góp, Tỷ giá, Phí (kèm Danh mục phí), Số tiền đích. Header minHeight 48: nhãn `label-lg` `on-surface` + dòng tóm tắt giá trị hiện tại `body-sm` `on-surface-variant` ("Không trả góp", "Phí 3.300 ₫ · Phí") + `expand_more`; content padding `space-sm 0 space-md`. Phí mở ra: ô "Số tiền phí" là `text-field` số tiền thường (không bàn phím số riêng, không dòng kết quả), ô "Danh mục phí" (mặc định "Phí"), chú thích `body-sm` "Ghi là khoản Chi của <Nguồn>". (DESIGN frontmatter line 415–422; §Components line ~1125)

UX-DR71: **swap-button.** Nút ⇄ tròn (icon `swap_vert`, hình 40px, vùng chạm 48, radius `full`) giữa Nguồn và Đích: nền `surface-container-high`, icon `primary`. Disabled (khi Đích là Quỹ riêng của người khác): icon `outline` và có dòng lý do ngay dưới. (DESIGN frontmatter line 445–452; §Components line ~1126)

UX-DR72: **record-form-panel** (expanded). Form ghi mở thành ngăn phải rộng 440 trên bảng Book, hoặc hộp thoại maxWidth 560 khi mở từ Home; nền `surface-container-lowest`, radius `xl`, padding `space-lg`, bóng `level-3`, tiêu đề `headline-sm`; bố cục trường giống điện thoại, không có lưới phím số. (DESIGN frontmatter line 676–683; §Components line ~1127)

UX-DR73: **summary-card.** Nền `surface-container-lowest`, radius `md`, padding `space-md`, bóng `level-1`; eyebrow `label-md` `on-surface-variant`; con số `currency-display` `primary` (âm: `expense-text` + `−`; trung tính: `on-surface`); chú thích `body-sm` `on-surface-variant`; ô con nền `surface-container-low` radius `DEFAULT`, số ô `label-lg`, chú thích ô `body-sm`. Biến thể: **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.13: biến thể Home gọn (dòng đầu "Kỳ này · khoảng · Ngày N/M" là heading, ô Thu/Chi không icon, cao ≤ ~180); ở Sổ, Báo cáo, S26 thay bằng `summary-strip`; chú thích phạm vi là `scope-note` (UX-DR428, UX-DR429, UX-DR431).
  - *Home* — eyebrow "Kỳ này" + khoảng Kỳ + "Ngày N/M"; nhãn "Còn lại kỳ này"; chú thích phạm vi ("Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi" và "Không gồm Quỹ riêng của người khác"); hai ô Thu/Chi có icon tròn tint và số có dấu. Cùng khung cho "Tổng của kết quả" ở Sổ mobile và tóm tắt ở Báo cáo.
  - *Thẻ theo Tài khoản tiền (S14)* — eyebrow "<Tài khoản tiền> · Kỳ này" + dòng công thức ("Số dư cuối = Số dư đầu + Thu − Chi + Chuyển khoản vào − Chuyển khoản ra. Phí chuyển khoản tính là Chi."); năm ô Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra, mỗi ô có dòng phụ (ngày hoặc số Giao dịch); bên phải, sau đường mảnh `outline-variant`, Số dư cuối lớn (`primary`; âm `expense-text`). Thu/Chi có dấu và màu Thu/Chi; Chuyển khoản vào/ra trung tính không dấu.
  - *Chi tiết thẻ tín dụng (S27)* — Dư nợ và Số phải trả không dấu, `on-surface` (`figureNeutralColor`), mỗi số có dòng giải thích; ngay dưới `button-primary` rộng hết "Trả 2.500.000 ₫ từ Techcombank" + dòng phụ "Mở Chuyển khoản Techcombank → VIB Card. Sửa được số tiền trước khi lưu."
  - Cấm: thanh tỉ lệ chia, "ai nợ ai", thanh % Ngân sách trên Home, badge "sức khoẻ tài chính".
  (DESIGN frontmatter line 492–510; §Components line ~1130–1133)

UX-DR74: **quick-record-button.** (Sửa theo Sprint Change Proposal 08/12/2026; chi tiết ở UX-DR422.) Một nút chính "+ Ghi khoản chi" nền `primary` chữ `on-primary` và hai nút phụ "+ Thu", "⇄ Chuyển khoản" kiểu `button-secondary`; `label-lg`, radius `lg`, minHeight 48, icon 20 theo màu chữ của nút; rộng theo nhãn, không khung chung, không gradient, không màu Thu/Chi. (DESIGN frontmatter `quick-record-button`; §Components "Home, tài khoản, báo cáo") **[Sửa 10/12/2026, Sprint Change Proposal 10/12/2026]** Từ Story 4.20 Home dùng `quick-entry-tile` (UX-DR450); `quick-record-button` chỉ còn là kiểu nút của widget S38 (UX-DR87 không đổi).

UX-DR75: **template-chip.** Hàng Mẫu cuộn ngang: nền `surface-container-lowest`, radius `md`, padding `space-sm space-md`, minHeight 56, bóng `level-1`; icon tròn 40 nền `primary-fixed` màu `on-primary-fixed-variant`; tiêu đề = tên Mẫu `label-lg`; dòng phụ `label-md` `on-surface-variant` = "số tiền · Tài khoản tiền" khi Mẫu có số tiền, chỉ "Tài khoản tiền" khi không. (DESIGN frontmatter line 520–532; §Components line ~1135)

UX-DR76: **account-card.** Nền `surface-container-lowest`, radius `md`, padding `space-md`, minHeight 64, icon 40 nền `surface-container`, bóng `level-1`; dòng tên `label-lg`; dòng loại `body-sm` `on-surface-variant` (Tài khoản ngân hàng, Ví điện tử, Thẻ tín dụng, Thẻ ghi nợ, Tiết kiệm, Bảo hiểm, Quỹ chung…); Số dư căn phải `currency-body` `on-surface`, âm có `−` và `expense-text`. Tag (`row-tag`) cạnh dòng loại: "Không tính vào tổng" khi tắt Tính vào tổng; "Tính như Chi" khi bật FR-50. Quỹ riêng của chính mình: tên Quỹ + badge "Quỹ riêng" thay dòng loại. Thẻ ghi nợ: dòng loại "Thẻ ghi nợ · Trừ vào <tài khoản liên kết>", không có số `[ASSUMPTION]`. Lưới 1/2/3 cột theo compact/medium/expanded. (DESIGN frontmatter line 533–547; §Components line ~1136; §Layout line ~1022–1024)

UX-DR77: **account-group-header.** Tên nhóm `label-lg` `on-surface-variant` + tổng nhóm `label-lg` `on-surface` tabular-nums + chevron `expand_more`; tổng âm có `−` và `expense-text`; cả hàng là nút thu gọn/mở, minHeight 48. Nhóm "Đã ẩn (N)" dùng cùng thành phần, mặc định thu gọn, nằm cuối danh sách, trên lối vào "Tài khoản tiền đã xoá". (DESIGN frontmatter line 548–556; §Components line ~1137)

UX-DR78: **primary-tabs.** Ba tab trên cùng của Báo cáo: Báo cáo · Xu hướng · Ngân sách (UX-Q4), ngay dưới thanh trên. Nền `surface`, chữ `on-surface-variant` `label-lg`; tab đang chọn: chữ `on-surface` đậm 700 + vạch chỉ báo `primary` cao 3px radius `full` dưới nhãn; đường mảnh `outline-variant` dưới cả hàng; minHeight 48, vùng chạm 48. Giá trị thị giác `[ASSUMPTION]` (chưa có mock). (DESIGN frontmatter line 566–578; §Components line ~1138)

UX-DR79: **segmented-tabs.** Tab breakdown trong tab Báo cáo, đúng thứ tự Danh mục · Tài khoản tiền · Quỹ · Người tạo: nền `surface-container`, radius `md`, đoạn chọn nền `primary` + chữ `on-primary` đậm, đoạn không chọn `on-surface-variant`, `label-md`, item radius `DEFAULT`, vùng chạm 48. Tab Danh mục có thêm bộ chuyển hai đoạn Chi · Thu (kiểu view-switcher, mặc định Chi) trên biểu đồ. (DESIGN frontmatter line 557–565; §Components line ~1139)

UX-DR80: **view-switcher.** Bộ chuyển cách xem Book (Ngày · Lịch · Tuần · Tháng · Tổng kết · Notes): nền `surface-container`, đoạn chọn nền `primary` + chữ `on-primary` đậm, đoạn không chọn không nền chữ thường `on-surface-variant`, `label-md`, radius `DEFAULT`, vùng chạm 48; cuộn ngang trên compact. (DESIGN frontmatter line 466–473; §Components line ~1140)

UX-DR81: **period-selector.** `‹ khoảng ›`: nền `surface-container-low`, radius `md`, padding `space-xs`; nhãn `label-lg` `on-surface`; icon lịch `primary`; nút ‹ › 40 radius `DEFAULT` `on-surface-variant` (vùng chạm 48); chú thích `label-md` `on-surface-variant` ("Kỳ bắt đầu ngày 5"). Chạm nhãn mở bottom-sheet "Khoảng báo cáo": Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn; hàng đang chọn có `check` và dòng phụ khoảng hiện tại. Home không có thành phần này (chỉ nhãn Kỳ tĩnh trong Period card). (DESIGN frontmatter line 453–465; §Components line ~1141) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.13: không có dòng chú thích dưới khoảng; "Kỳ bắt đầu ngày N" chỉ trong sheet (UX-DR431).

UX-DR82: **filter-chip** (chưa chọn). Nền `surface-container-low`, chữ `on-surface-variant` `label-md`, radius `full`, padding `space-xs space-sm-md`, minHeight 32 (vùng chạm 48); nội dung "Danh mục: Tất cả" + `expand_more`. Hàng chip của Sổ: Tài khoản tiền · Danh mục · Người tạo · Tag · Loại · Khoảng thời gian ("Khoảng thời gian: Cả Kỳ"); cuộn ngang trên compact. (DESIGN frontmatter line 474–481; §Components line ~1142)

UX-DR83: **filter-chip-active** (đang lọc). Nền `primary-container`, chữ `on-primary-container` `label-md`, icon đầu `check`, nút ✕ (`close`) riêng ở cuối có vùng chạm 48 riêng, không chồng vùng chạm của chip; radius `full`, padding `space-xs space-sm-md`, minHeight 32. (DESIGN frontmatter line 482–491; §Components line ~1142)

UX-DR84: **chart-frame.** Khung chung cho mọi biểu đồ (phân bổ Danh mục, xu hướng nhiều khoảng, Ngân sách, tài sản ròng): nền `surface-container-lowest`, radius `lg`, padding `space-md`, bóng `level-1`; tiêu đề `label-lg`; **một dòng tóm tắt bằng chữ** `body-md` `on-surface` ("Chi lớn nhất: Ăn uống 7.600.000 ₫, 38%"); biểu đồ; chú giải `body-sm` (dấu 12px + tên + giá trị + %, không bao giờ chỉ màu); nút "Xem dạng bảng". Track `surface-container`, khe phân đoạn 2px màu `surface-container-lowest`, lưới `outline-variant`, nhãn trục `label-md` `on-surface-variant` ghi đủ số tiền, không viết tắt "10M". Phân bổ Danh mục = **biểu đồ vòng (donut)** + danh sách chú giải (Story 24.13); palette `chart-1`…`chart-8`, "Khác" = `chart-8`, `repeatPattern` từ Danh mục thứ 9. Xu hướng: mỗi Kỳ một nhóm cột Thu (`income`) / Chi (`expense`) + đường Còn lại có điểm (`chart-line`). Danh sách "Chi tiết theo Danh mục" dưới biểu đồ: mỗi Danh mục cha một hàng (dấu màu + tên + "N Danh mục con" + số tiền + %), chevron mở/gập. (DESIGN frontmatter line 778–802; §Components line ~1143)

UX-DR85: **net-worth-chart.** Đầu màn Tài khoản tiền (S24) trong chart-frame, cao 160: dòng tóm tắt ("Tài sản ròng 25.940.000 ₫ ngày 25/11/2026, tăng 2.540.000 ₫ so với Kỳ …"); đường tài sản ròng `primary` 2px, một điểm 6px mỗi Kỳ; đường tổng tài sản (liền) và tổng nợ (gạch) cùng `chart-line`, phân biệt bằng kiểu nét không bằng màu; **không có nhãn trục tung** — giá trị ở chú giải (Tài sản ròng · Tổng tài sản · Tổng nợ) và "Xem dạng bảng"; chú thích phạm vi "Chỉ gồm Tài khoản tiền bật Tính vào tổng. Không gồm Quỹ riêng của người khác." (DESIGN frontmatter line 803–812; §Components line ~1144)

UX-DR86: **budget-bar.** Track `surface-container`, cao 12, radius `full`; chiều dài đầy = `max(đã chi, hạn mức)`; phần trong hạn mức `primary`; phần vượt `expense` cách khe 2px màu `surface-container-lowest`, kèm chữ "Vượt 600.000 ₫" `expense-text` có biểu tượng; chưa vượt: "Còn 200.000 ₫"; nhãn `label-md`. Mỗi hàng: tên Danh mục + "đã chi / hạn mức". Hàng tổng Ngân sách ở đầu; Danh mục chưa có Ngân sách xếp dưới, ghi "Chưa đặt", không có thanh. Chỉ ở Báo cáo › Ngân sách và Book › Tổng kết, không ở Home. (DESIGN frontmatter line 813–823; §Components line ~1145)

UX-DR87: **widget** (Android). Nền `surface-container-lowest` với độ trong suốt Người dùng chọn 0–100%, radius theo widget hệ thống, tiêu đề `label-md`, số `label-lg`, nút theo kiểu quick-record-button mới (Chi nút chính, Thu và Chuyển khoản nút phụ có viền, màu theo chủ đề màu đang chọn, không màu Thu/Chi [Vuong xác nhận 08/12]; Sprint Change Proposal 08/12/2026); khi khoá app bật, vùng số hiện "Mở khoá để xem". (DESIGN frontmatter line 846–852; §Components line ~1146)

UX-DR88: **pin-pad** (Khoá app S6). Tiêu đề `headline-sm`; hàng chấm 12px (đã nhập: chấm đặc `on-surface`; trống: chấm viền `outline`; không hiện chữ số); lưới phím tròn 64 (nền `surface-container`, chữ `on-surface` `headline-md`, radius `full`); nút sinh trắc khi có; "Quên PIN?" dạng `button-text`. (DESIGN frontmatter line 836–845; §Components line ~1149)

##### F. Do's and Don'ts (quy tắc kiểm được)

UX-DR89: **Spine thắng mockup; dữ liệu người dùng không dịch.** Khi mockup mâu thuẫn DESIGN.md, theo DESIGN.md; mockup dùng dữ liệu mẫu tiếng Anh nhưng dữ liệu người dùng không bao giờ được dịch (FR-44); không nhãn nào được viết cứng theo một ngôn ngữ trong thiết kế. (DESIGN line ~855, ~1005)

UX-DR90: **Một màu thương hiệu.** `{colors.primary}` chỉ cho hành động và chỉ báo đang chọn; cấm dùng jade tô số tiền Thu. (DESIGN §Do's and Don'ts line ~1155)

UX-DR91: **Giới hạn amber.** Amber chỉ cho Pending sync / cần chú ý; cấm cho Chi, trong biểu đồ, cho thông báo, cho "quyết toán chia tiền". (DESIGN §Do's and Don'ts line ~1156)

UX-DR92: **Màu và dấu số tiền (kiểm tra cấm).** Cấm `{colors.error}` cho Chi; cấm tô chữ số tiền bằng `{colors.income}` / `{colors.expense}`; cấm tô màu Thu/Chi cho Chuyển khoản. (DESIGN §Do's and Don'ts line ~1157)

UX-DR93: **Quy tắc tổng Thu/Chi.** Tổng không gồm Chuyển khoản, **trừ** Chuyển khoản tính như Chi (FR-50); phí chuyển khoản là Chi. Cấm cộng Chuyển khoản thường vào tổng; cấm bỏ Chuyển khoản tính như Chi hay phí ra khỏi tổng Chi. (DESIGN §Do's and Don'ts line ~1158)

UX-DR94: **Mọi tổng, Số dư âm, Còn lại âm có dấu hoặc nhãn.** Cấm hai số cùng cỡ chỉ khác màu (kiểu ô lịch không nhãn). (DESIGN §Do's and Don'ts line ~1159)

UX-DR95: **Focus ring hai tông bắt buộc.** `focus-ring` trên mọi phần tử tương tác; cấm bỏ vòng tiêu điểm hay dùng vòng một màu trùng nền jade. (DESIGN §Do's and Don'ts line ~1161)

UX-DR96: **Trung thực về trạng thái.** Chỉ có pill "Pending sync" trên từng Giao dịch chưa đồng bộ; cấm tuyên bố toàn cục "đã đồng bộ hết", "đã xác minh", "đã mã hoá". (DESIGN §Brand & Style line ~867; §Do's and Don'ts line ~1163)

UX-DR97: **Riêng tư Quỹ riêng.** Badge "Quỹ riêng của <Thành viên>" trung tính có khoá; cấm hiện tên Quỹ / Số dư Quỹ riêng của người khác; cấm dùng màu cảnh báo cho riêng tư. (DESIGN §Do's and Don'ts line ~1164)

UX-DR98: **Ô số tiền theo đồng.** Có phím `000`; cấm hiểu số theo nghìn; cấm chip +10k / +50k. (DESIGN §Do's and Don'ts line ~1165)

UX-DR99: **Khung điều hướng.** Một household-switcher trên top-app-bar; nút [+] giữa bottom-nav. Cấm chuông thông báo trên header, switcher lặp, FAB góc phải. (DESIGN §Do's and Don'ts line ~1166)

UX-DR100: **Bo góc.** Thẻ và hàng `{rounded.md}`, chip/pill `{rounded.full}`; cấm góc vuông và bo thẻ 20–24px. (DESIGN §Do's and Don'ts line ~1167)

UX-DR101: **Không cắt nội dung, vùng chạm đủ.** `minHeight` và chữ xuống dòng ở cỡ chữ 200%, vùng chạm 48dp; cấm `height` cố định cắt số tiền, nhãn hay dấu tiếng Việt; cấm vùng chạm dưới 48dp trên điện thoại (dưới 24px trên desktop). (DESIGN §Do's and Don'ts line ~1168)

UX-DR102: **Bóng chỉ qua token.** Bóng là token `elevation` có cặp `-dark`; cấm giá trị `rgba` / hex viết thẳng trong thành phần; cấm giữ bóng sáng ở chế độ tối. (DESIGN §Do's and Don'ts line ~1169)

UX-DR103: **Không có khái niệm chia tiền/công nợ giữa Thành viên.** Cấm avatar Thành viên chồng nhau, thanh tỉ lệ chia, "ai nợ ai"; cấm thanh % Ngân sách trên Home và badge "sức khoẻ tài chính". (DESIGN §Brand & Style line ~869; §Components summary-card line ~1133)

##### Open items ảnh hưởng triển khai

- **O-4 `primary-container` trùng `primary`** (`#0F766E`) — filter-chip-active và mục sidebar-nav đang chọn trông như nút chính. Chưa quyết: giữ, hay đổi sang `primary-fixed` / `on-primary-fixed-variant` (7.25:1). Ảnh hưởng UX-DR46, UX-DR83; cặp on-primary-container/primary-container chỉ 4.56:1 (sát ngưỡng). Focus ring đã xử lý vấn đề tiêu điểm; phần còn lại là thẩm mỹ. (DESIGN §Open items line ~1177; frontmatter line 18)
- **O-8 Nền icon Danh mục** — trung tính `surface-container-high` là `[ASSUMPTION]`; ảnh hưởng transaction-row, picker-sheet. (line ~1178)
- **O-10 Màu gờ Ghi chú theo ngày** — sáu màu `accentPalette` của day-note-card là `[ASSUMPTION]` tạm; xem lại khi làm S15. (line ~1179)
- **Vai trò màu tối `[ASSUMPTION]` (còn lại từ O-1 đã đóng)** — `primary-container-dark`, `on-primary-container-dark`, `primary-fixed-dark` (có thể quá sáng trên surface-dark ở template-chip), `on-primary-fixed-variant-dark`, `surface-container-high-dark`, `surface-container-highest-dark`, `outline-variant-dark`, `error*-dark`, `inverse-*-dark` (và `inverse-surface` / `inverse-on-surface` sáng) phải xác nhận khi render màn tối đầu tiên; các cặp tương phản liên quan cần đo lại. (line 45–46, 62–90; ~1183)
- **Quy tắc màu Danh mục thứ 9+ / do Người dùng tạo** (xoay vòng bỏ `chart-8` + vân chéo) là `[ASSUMPTION]` (O-3 đã đóng nhưng quy tắc này còn giả định). (line ~985, ~1185, ~1188)
- **Kiểu hiển thị còn `[ASSUMPTION]` từ O-7**: Thu âm (row-tag "Giảm thu"), thẻ ghi nợ trong danh sách Tài khoản tiền (không có số). (line ~1087, ~1136, ~1188)
- **Bộ cặp màu Thu/Chi định sẵn (FR-25)** — `[ASSUMPTION]`, dựng khi làm màn S34. (line ~893)
- **primary-tabs** — chưa có mock; giá trị thị giác là `[ASSUMPTION]`. (line 567, ~1138)
- **Nhãn tiếng Việt bottom-nav** (Trang chủ · Sổ · [+] · Báo cáo · Hộ) — `[ASSUMPTION — UX-Q5]`. (line ~1077)
- **Ô tìm trong picker-sheet** khi danh sách dài hơn một màn — `[ASSUMPTION]`. (line ~1120)
- Bảng giả định đầy đủ (owner, điều kiện xem lại) nằm cuối EXPERIENCE.md. (line ~1173)

#### Từ EXPERIENCE.md

Nguồn: `ux-designs/ux-our-money-management-2026-11-24/EXPERIENCE.md` (status: final, cập nhật 2026-11-25). Spine thắng mockup khi mâu thuẫn. Token hình thức (`{colors.*}`, `{components.*}`) thuộc DESIGN.md; ở đây chỉ ghi hành vi. Mọi bề mặt S1–S40 thuộc P1 (spine là spine P1); các phần P2/P3 được đánh dấu tại chỗ.

##### 1. Nền tảng và nguyên tắc chung

UX-DR104: Một bộ mã Flutter cho **app Android** và **bản web PWA** (điện thoại một cột + máy tính có sidebar). Người dùng iPhone ở P1–P2 dùng bản web trên Safari; app iOS từ P3 (ngoài spine). (EXPERIENCE §Foundation; addendum §1, PRD §9.1, FR-21, NFR-3)
UX-DR105: Hệ UI là Material 3 qua thư viện `material` của Flutter, theme theo token DESIGN.md; chỉ tuỳ biến những hành vi spine ghi khác mặc định Material (UX-Q15 đã đóng). (EXPERIENCE §Foundation)
UX-DR106: Ngôn ngữ giao diện: tiếng Việt hoàn chỉnh ở P1; tiếng Anh được phép thiếu màn, chỗ thiếu hiện tiếng Việt. Mỗi Người dùng chọn riêng, đồng bộ theo Người dùng. Lần đầu mở app: theo ngôn ngữ thiết bị nếu là vi hoặc en; ngôn ngữ khác → tiếng Việt. Nhãn tiếng Việt trong spine là bản P1 chính thức. (EXPERIENCE §Foundation; FR-43, FR-44, FR-45)
UX-DR107: Mô hình Quỹ trong UI: Quỹ là **Tài khoản tiền loại Quỹ**; Giao dịch **không có trường Quỹ**; Thu/Chi trong Quỹ riêng của người khác bị ẩn hoàn toàn; chỉ Chuyển khoản vào/ra hiện, phía Quỹ ghi "Quỹ riêng của <tên Thành viên>". (EXPERIENCE §Foundation; FR-13, addendum §3)
UX-DR108: Áp quy tắc ưu tiên Money Manager đúng thứ tự: (1) điều PRD đã ghi thắng (kể cả "khác MM có chủ đích" và danh sách "Không chép" addendum §11); (2) chi tiết PRD chưa viết của tính năng chung theo MM **Android 4.13.3**; (3) không áp cho phần riêng OurMoney (Hộ, Vai trò, Quỹ riêng, Gói, Trợ lý AI) — nghi ngờ thì hỏi chủ sản phẩm. Không chép giao diện MM; hình thức theo DESIGN.md. (EXPERIENCE §Foundation, §Inspiration & Anti-patterns; PRD §0)
UX-DR109: Dữ liệu người dùng (tên Quỹ, Danh mục, Tài khoản tiền, Mẫu, ghi chú) không bao giờ được dịch, kể cả khi mockup dùng dữ liệu mẫu tiếng Anh. (EXPERIENCE §Mockup intro, §Voice and Tone; FR-44)
UX-DR110: Cấm các mẫu tài chính chia tiền: không tỉ lệ chia (50/50, 60/40), không "ai nợ ai", không quyết toán; không avatar Thành viên chồng nhau. (EXPERIENCE §Inspiration & Anti-patterns)
UX-DR111: Cấm khẳng định không đúng sự thật: không có câu/nhãn "đã mã hoá", "đã xác minh", "đã đồng bộ hết", "khớp sao kê", không cột/nhãn "Đã đồng bộ" (đồng bộ xong là không có dấu gì). (EXPERIENCE §Inspiration & Anti-patterns; PRD §8, FR-20)
UX-DR112: Cấm trò chơi hoá và thông báo trong app: không badge "sức khoẻ tài chính", không chuỗi ngày ghi, không emoji khen thưởng, không chuông/hộp thư thông báo trong app ở P1, không hoạt ảnh chúc mừng. (EXPERIENCE §Inspiration & Anti-patterns, §Interaction Primitives › Không dùng)
UX-DR113: Cấm "Chế độ đối chiếu", ô đánh dấu khớp, "Mark all matched" — đối chiếu là so bằng mắt (UJ-3). (EXPERIENCE §Inspiration & Anti-patterns)
UX-DR114: Cấm trường/chip/cột "Quỹ" trên Giao dịch và dòng gộp "Quỹ riêng" trong breakdown. (EXPERIENCE §Inspiration & Anti-patterns; FR-13)
UX-DR115: Cấm thanh % Ngân sách trên Home (Ngân sách chỉ ở Báo cáo và Sổ › Tổng kết); cấm bàn phím hiểu số theo nghìn và chip +10k/+50k/+100k. (EXPERIENCE §Inspiration & Anti-patterns)
UX-DR116: Màu amber chỉ dùng cho dấu chờ đồng bộ; không dùng indigo cho đồng bộ. (EXPERIENCE §Inspiration & Anti-patterns)
UX-DR117: Không dùng từ tự chế (*Ledger Fund, Household Fund, Source, Timestamp, Family Owner, Cloud Vault, Records, Deposits, Reallocated*); chỉ dùng thuật ngữ PRD §3. (EXPERIENCE §Inspiration & Anti-patterns)

##### 2. Khung điều hướng

UX-DR118: Mốc cửa sổ theo lớp kích thước Material 3, cùng số với DESIGN.md: **compact** < 600dp, **medium** 600–839dp, **expanded** ≥ 840dp. (EXPERIENCE §IA › Khung điều hướng)
UX-DR119: Compact/medium: `{components.top-app-bar}` có household-switcher (*Nhà Minh ▾*) + role-chip; chỉ **một** switcher trong app. (EXPERIENCE §IA › Khung điều hướng)
UX-DR120: Compact/medium: `{components.bottom-nav}` 5 ô **Trang chủ · Sổ · [+] · Báo cáo · Hộ** (*Home · Book · [+] · Reports · Household*), ô giữa là `{components.fab-record}`; Người xem có 4 ô, không có [+]. Nhãn là `[ASSUMPTION — UX-Q5]`. (EXPERIENCE §IA › Khung điều hướng) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: **Trang chủ · Sổ · [+] · Báo cáo · Tài khoản**, Vuong chốt 08/12/2026, hết `[ASSUMPTION]` (UX-DR442).
UX-DR121: Tab **Hộ** là hub, đúng thứ tự: Thành viên & Lời mời · Cài đặt Hộ · Tài khoản tiền · Quỹ · Danh mục · Mẫu giao dịch · Giao dịch định kỳ · Thùng rác · Cài đặt. (EXPERIENCE §IA › Khung điều hướng) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: hub **Hộ và Cài đặt** mở từ nút ⚙, thứ tự Thành viên & Lời mời · Cài đặt Hộ · Danh mục · Mẫu giao dịch · Giao dịch định kỳ · Thùng rác · Cài đặt; Tài khoản tiền và Quỹ sang tab Tài khoản (UX-DR443). **[Sửa 08/12/2026, Đám tiệc]** Epic 15 thêm mục Đám tiệc giữa Cài đặt Hộ và Danh mục (UX-DR497). **[Sửa 13/12/2026, Ăn uống]** Epic 21 thêm mục Ăn uống ngay sau Đám tiệc, chỉ hiện khi Hộ bật module (riêng Chủ hộ luôn thấy) (UX-DR510).
UX-DR122: Modal chồng tối đa một lớp `[ASSUMPTION]`. (EXPERIENCE §IA › Khung điều hướng)
UX-DR123: Expanded: `{components.sidebar-nav}` thứ tự: household-switcher ở đầu → nút "+ Ghi giao dịch" (UX-DR423) → Home · Book · Reports · Money accounts · Funds · Categories · Household & members · Settings → cuối: trạng thái đồng bộ + người dùng. (EXPERIENCE §IA › Khung điều hướng) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: … → Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt → … (UX-DR443).
UX-DR124: Bố cục Home (đã chốt) đúng thứ tự: dòng "N Giao dịch chờ đồng bộ" ở đầu nội dung ngay dưới dải offline (ẩn khi N = 0, không chạm được) → Period card (Kỳ, ngày N/M, Thu, Chi, Còn lại; nhãn Kỳ tĩnh, **không** có period-selector) → nút ghi nhanh "+ Ghi khoản chi" (chính) · "+ Thu" · "⇄ Chuyển khoản" (phụ) (UX-DR422) → hàng Mẫu giao dịch (cuộn ngang, có *Sửa*) → Số dư Tài khoản tiền theo nhóm + tổng → 5 Giao dịch gần đây (*Xem tất cả trong Sổ*). Heading: "Kỳ này", "Ghi nhanh", "Mẫu giao dịch", "Số dư", "Giao dịch gần đây". Mockup: `mockups/key-home-mobile.html`. (EXPERIENCE §IA › Home) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.15: thứ tự mới Period card gọn → (banner AI) → Ghi nhanh → Mẫu → Giao dịch gần đây → Số dư thu gọn theo nhóm + "Xem Tài khoản tiền"; heading "Kỳ này" là dòng đầu của Period card (UX-DR431, UX-DR434). **[Sửa 10/12/2026, Sprint Change Proposal 10/12/2026]** Từ Story 4.20: "Ghi nhanh" là ba ô bằng nhau Chi | Thu | Chuyển (UX-DR450), thay ba nút của UX-DR422.
UX-DR125: Báo cáo có ba tab trên cùng `{components.primary-tabs}` **Báo cáo · Xu hướng · Ngân sách** (S16 · S17 · S18); nút Xuất trên thanh trên; tab mở lần đầu là Báo cáo; giữ tab đang xem khi rời và quay lại trong phiên `[ASSUMPTION]` (UX-Q4 đã đóng). (EXPERIENCE §IA › Báo cáo)
UX-DR126: Màn con mở từ một tab (Tài khoản tiền, chi tiết Tài khoản tiền, chi tiết thẻ, Quỹ, Danh mục…) giữ bottom-nav với tab cha đang chọn; bottom-nav **ẩn** ở S11 và màn sửa toàn phần (sửa Ngân sách, S25, S15, các form khác), nơi thanh trên có ✕ hoặc quay lại + tiêu đề. (EXPERIENCE §IA › Màn con và bottom-nav) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: ví dụ tab cha là Tài khoản; hub "Hộ và Cài đặt" và màn con của nó không có bottom-nav (UX-DR443).

##### 3. Quyết định vị trí A–M

UX-DR127: **A** — Cài đặt của Hộ (ngày bắt đầu Kỳ + ngày đầu tuần, Carry-over, bật/tắt Danh mục con, Tiền tệ phụ + tỷ giá) nằm ở mục **Cài đặt Hộ** trong hub Hộ (mobile) / **Household & members** (desktop). (EXPERIENCE §IA › Quyết định vị trí A–M) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: Cài đặt Hộ trong hub **Hộ và Cài đặt** ở mọi cỡ cửa sổ (UX-DR443).
UX-DR128: **B** — Quỹ là mục **Quỹ** riêng (hub + sidebar), là cách xem lọc các Tài khoản tiền loại Quỹ. (EXPERIENCE §IA › A–M) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: Quỹ là đoạn **Quỹ** của tab Tài khoản (`segmented-tabs` Tài khoản tiền · Quỹ) (UX-DR442).
UX-DR129: **C** — Biểu đồ tài sản ròng ở đầu màn **Tài khoản tiền** (S24). (EXPERIENCE §IA › A–M) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.18: thu thành một hàng tóm tắt, chạm mở biểu đồ; < 3 Kỳ không có biểu đồ (UX-DR440).
UX-DR130: **D** — Ngân sách (đặt và xem) ở tab **Ngân sách** trong **Báo cáo**; sửa hạn mức là màn con toàn phần. (EXPERIENCE §IA › A–M)
UX-DR131: **E** — Danh sách Ghi chú theo ngày là cách xem **Notes** trong bộ chuyển cách xem của Sổ. (EXPERIENCE §IA › A–M)
UX-DR132: **F** — Xuất Excel có ở cả hai chỗ: nút Xuất ở Báo cáo/Sổ (chọn định dạng + khoảng) **và** Cài đặt cạnh JSON. (EXPERIENCE §IA › A–M)
UX-DR133: **G** — Lối vào Tài khoản tiền đã xoá ở cuối màn **Tài khoản tiền**. (EXPERIENCE §IA › A–M)
UX-DR134: **H** — Chuyển quyền Chủ hộ trên **chi tiết Thành viên** (S22); Rời Hộ và Xoá Hộ ở cuối **Thành viên & Lời mời** (S21). (EXPERIENCE §IA › A–M)
UX-DR135: **I** — Màn mở đầu của Sổ và độ trong suốt widget ở **Cài đặt › Hiển thị**, cạnh sáng/tối. (EXPERIENCE §IA › A–M)
UX-DR136: **J** — Chính sách bảo mật và rút lại đồng ý ở **Cài đặt › Giới thiệu & pháp lý**. (EXPERIENCE §IA › A–M)
UX-DR137: **K** — Gợi ý "Thêm vào màn hình chính" hiện **một lần** ngay sau khi nhận Lời mời / đăng nhập trên Safari iPhone; cảnh báo dữ liệu chưa đồng bộ lặp theo quy tắc §Đồng bộ. (EXPERIENCE §IA › A–M)
UX-DR138: **L** — Desktop: Templates, Recurring, Trash nằm **dưới Settings**. (EXPERIENCE §IA › A–M, §IA › Khung điều hướng) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: thay bằng hub Hộ và Cài đặt như mobile (UX-DR443).
UX-DR139: **M** — Sửa / dừng Trả góp có ở cả **chi tiết thẻ tín dụng** (S27) lẫn **chi tiết Giao dịch Chi gốc** (S12), là cùng một hành động. (EXPERIENCE §IA › A–M)

##### 4. Danh mục bề mặt S1–S40

Tất cả là P1. Không có bề mặt nào chỉ thuộc P2/P3. Ghi chú nền tảng: S5 chỉ Safari iPhone; S38, S39 chỉ app Android (widget iOS là P3).

UX-DR140: **S1 Đăng nhập** — Mục đích: đăng nhập bằng Google, email/mật khẩu, tạo tài khoản email, quên mật khẩu. Điểm vào: lối vào app (mobile, desktop). Nội dung/hành động: "Tiếp tục với Google" · "Đăng nhập bằng email" · "Tạo tài khoản bằng email" (chi tiết §Đăng nhập). Offline: "Cần mạng để đăng nhập" + "Thử lại". FR-1. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §Đăng nhập và tài khoản, UJ-1)
UX-DR141: **S2 Đồng ý xử lý dữ liệu** — Màn đồng ý (dữ liệu nhạy cảm, link chính sách) sau đăng nhập lần đầu, cùng hành vi trên mobile/desktop; người dùng xác nhận để tiếp tục. CR-1, CR-2. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, UJ-1 bước 2)
UX-DR142: **S3 Tạo Hộ / "Tôi có mã mời"** — Nhập tên Hộ, ngày bắt đầu Kỳ, Tiền chính; hoặc "Tôi có mã mời"/"Tham gia bằng mã". Điểm vào: lối vào lần đầu (khi chưa có Hộ); Hộ thứ hai từ switcher (S9). Sau tạo: Home Hộ mới có Danh mục mặc định, chưa có Tài khoản tiền. Offline: "Cần mạng để tạo Hộ" + "Thử lại". FR-3, FR-4, FR-11, FR-23, FR-44. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §State Patterns, UJ-1 bước 3)
UX-DR143: **S4 Nhận Lời mời** — Vào Hộ qua deep link hoặc mã; điểm vào: link mời, "Tham gia bằng mã" ở S3 và S9. Trạng thái: hết hạn / đã dùng / bị thu hồi → nêu lý do + "Hỏi Chủ hộ gửi Lời mời mới"; mã sai → "Mã không đúng hoặc đã hết hạn" + nhập lại; offline → "Cần mạng để nhận Lời mời" + "Thử lại", link mời được giữ để mở lại sau. FR-4, FR-21. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §State Patterns, UJ-1 bước 8)
UX-DR144: **S5 Gợi ý "Thêm vào màn hình chính"** — Chỉ Safari iPhone (bản web), hiện một lần sau S4/S1; không có trên desktop. Nội dung: hướng dẫn thêm và vì sao (dữ liệu chưa đồng bộ có thể mất nếu không mở web 7 ngày; nhắc ghi sổ chỉ chạy khi đã thêm). FR-56, addendum §10; quyết định K. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, UJ-1 bước 10, §Đồng bộ & offline)
UX-DR145: **S6 Màn khoá (PIN / sinh trắc) + cài PIN** — Phủ mọi màn khi khoá; cài ở S34 › Bảo mật. Màn đa nhiệm không hiện số tiền; form đang mở giữ nguyên dưới màn khoá; "Quên PIN?" → đăng nhập lại, giữ dữ liệu chưa đồng bộ. FR-2, FR-21. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §State Patterns › App bị khoá, §Đăng nhập, UJ-2 bước 1)
UX-DR146: **S7 Màn bắt buộc cập nhật** — Màn hệ thống chặn, có nút cập nhật; không ghi được; `[ASSUMPTION]` chặn toàn bộ kể cả xem. FR-36. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §State Patterns)
UX-DR147: **S8 Trang xoá tài khoản công khai** — URL web ngoài app, một trang, không dùng khung điều hướng của app; đăng nhập (Google/email) → luồng hai bước như S37; trạng thái lỗi (xem §Đăng nhập). Offline: "Cần mạng" + Thử lại. FR-31, CR-10. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §Đăng nhập và tài khoản, HV-21)
UX-DR148: **S9 Household switcher** — Ở thanh trên (mobile) / đầu sidebar (desktop). Danh sách Hộ kèm Vai trò; chọn → toàn app đổi Hộ; cuối danh sách "Tạo Hộ mới" (→ S3) · "Tham gia bằng mã" (→ nhập mã → S4). Chỉ một Hộ hiện tại. FR-3, FR-4. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §Component Patterns)
UX-DR149: **S10 Home** — Tab Trang chủ / Home. Ghi nhanh + liếc số dư: dòng chờ đồng bộ, Period card, nút ghi nhanh, hàng Mẫu, Số dư theo nhóm, 5 Giao dịch gần đây (bố cục ở §2). Biến thể Vai trò: Người xem không có nút ghi nhanh, hàng Mẫu, [+]. Quyền riêng tư: Quỹ riêng của mình hiện trong Số dư với private-fund-badge; Quỹ riêng của người khác không có dòng, không vào tổng; Period card luôn ghi "Không gồm Quỹ riêng của người khác". Hộ mới: khối Số dư là empty-state. FR-7, FR-13, FR-16, FR-20, FR-23, FR-25. Phase P1. Mockup: `mockups/key-home-mobile.html`. (EXPERIENCE §Danh mục bề mặt, §IA › Home, UJ-2)
UX-DR150: **S11 Form Giao dịch** — Ghi Thu / Chi / Chuyển khoản nội bộ; ghi từ Mẫu. Điểm vào mobile: [+], nút ghi nhanh, hàng Mẫu, tiêu đề ngày ở Sổ › Ngày, S26, S27 (UX-DR426), widget, nhắc, Sao chép (S12), nút "Trả" ở S27; desktop: `{components.record-form-panel}` từ "+ Ghi giao dịch" trên sidebar ở mọi màn (UX-DR423), nút ghi nhanh ở Home, "Giao dịch mới" / "Chuyển khoản" ở đầu trang Book (UX-DR424), tiêu đề ngày ở S26, S27; ở S26/S27 mọi lối ghi điền sẵn Tài khoản tiền đó (UX-DR427). Không có với Người xem. Chi tiết trường và hành vi ở §6. FR-11, FR-14, FR-16, FR-19, FR-45, FR-53; HV-1…5, 12, 16, 17. Phase P1. Mockup: `mockups/key-quick-add-mobile.html` (từ Mẫu, offline, trạng thái lỗi), `mockups/key-record-form-transfer-mobile.html` (đủ trường, Chuyển khoản có phí, Chi trên thẻ, picker Danh mục, picker Đích). (EXPERIENCE §Danh mục bề mặt, §S11 Form Giao dịch, UJ-2, UJ-3)
UX-DR151: **S12 Chi tiết Giao dịch** — Lịch sử sửa, ảnh, Sao chép, Xoá, khối Trả góp. Điểm vào: chạm dòng (mobile); Enter / chạm dòng bảng → ngăn bên (desktop). Biến thể Vai trò/riêng tư: Người xem không có Sửa/Xoá/Sao chép; Chuyển khoản chạm Quỹ riêng của người khác theo bảng quyền §Quyền riêng tư › S12 hành động. Xoá → S12 đóng, tiêu điểm tới hàng kế tiếp + snackbar. FR-14, FR-15, FR-19, FR-51, FR-53. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-1, HV-6, §Quyền riêng tư)
UX-DR152: **S13 Sổ (mobile)** — Tab Sổ; cách xem Ngày · Lịch · Tuần · Tháng · Tổng kết · Notes; tìm, lọc, chọn nhiều, Xuất (menu ⋮ chứa "Chọn" và "Xuất"). Không có trên desktop (thay bằng S14). Người xem: xem, tìm, lọc, xuất; không chọn nhiều/sửa. Tổng luôn ghi chú phạm vi Quỹ riêng. FR-25, FR-31, FR-52, FR-54, FR-55; HV-7…10. Phase P1. Mockup: `mockups/key-book-mobile.html`. (EXPERIENCE §Danh mục bề mặt, UJ-2)
UX-DR153: **S14 Sổ dạng bảng (desktop)** — Book trên expanded: `{components.book-table}`, lọc nhiều điều kiện, thẻ tóm tắt theo Tài khoản tiền, thanh chọn nhiều, dải "Tổng của kết quả" ở chân bảng; không có bộ chuyển cách xem; điều hướng bàn phím đầy đủ (§7). Không có trên mobile. FR-7, FR-21, FR-25, FR-52. Phase P1. Mockup: `mockups/key-book-desktop.html`. (EXPERIENCE §Danh mục bề mặt, UJ-3, §Bàn phím trên desktop)
UX-DR154: **S15 Form Ghi chú theo ngày** — Mở từ Sổ (Ngày: chạm `day-note-card` để sửa; Lịch; Notes), không từ tiêu đề ngày (UX-DR426); cùng hành vi mobile/desktop; màn sửa toàn phần (không bottom-nav). Chủ hộ, Người ghi. FR-55; HV-10. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-10)
UX-DR155: **S16 Báo cáo theo khoảng** — Báo cáo › tab Báo cáo (Reports › Báo cáo trên desktop). Breakdown theo Danh mục, Tài khoản tiền, Quỹ, Người tạo; công tắc "Loại Giao dịch điều chỉnh khỏi Thu/Chi"; Xuất. Mọi Vai trò xem theo quyền xem; con số không gồm Quỹ riêng của người khác, có chú thích. FR-8, FR-13, FR-24, FR-31, FR-50; HV-3, HV-18. Phase P1. Mockup: `mockups/key-period-report-mobile.html` cột 1. (EXPERIENCE §Danh mục bề mặt, UJ-3, UJ-5)
UX-DR156: **S17 Xu hướng** — Báo cáo › tab Xu hướng: xu hướng nhiều khoảng; xu hướng của một Danh mục. FR-24; HV-8. Phase P1. Mockup: `mockups/key-period-report-mobile.html` cột 2. (EXPERIENCE §Danh mục bề mặt, HV-8)
UX-DR157: **S18 Ngân sách** — Báo cáo › tab Ngân sách (D): đặt và so với thực chi. Chủ hộ đặt/sửa; mọi Thành viên xem theo quyền xem. FR-26; HV-11. Phase P1. Mockup: `mockups/key-budget-mobile.html`. (EXPERIENCE §Danh mục bề mặt, UJ-3, HV-11)
UX-DR158: **S19 Sheet Xuất** — Bottom-sheet chọn định dạng và khoảng; điểm vào: Báo cáo, Sổ (menu ⋮), Cài đặt. Mọi Vai trò, theo quyền xem. FR-31, FR-57; HV-2. Phase P1. Mockup: `mockups/key-period-report-mobile.html` cột 4. (EXPERIENCE §Danh mục bề mặt, HV-2)
UX-DR159: **S20 Hub Hộ** — Tab Hộ (mobile) liệt kê 9 mục theo thứ tự ở §2; desktop không có (thay bằng sidebar). Không FR riêng. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §IA)
UX-DR160: **S21 Thành viên & Lời mời** — Hộ › Thành viên & Lời mời / Household & members. Tạo Lời mời ("Tạo Lời mời" → chọn Vai trò → link + mã → bảng chia sẻ), danh sách Lời mời đang chờ kèm hạn và "Thu hồi"; cuối màn: Rời Hộ, Xoá Hộ (Chủ hộ). Người ghi không có nút quản lý Thành viên. FR-4, FR-6, FR-31; HV-21. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §Bề mặt kiểu cài đặt, UJ-1 bước 7)
UX-DR161: **S22 Chi tiết Thành viên** — Từ S21: đổi Vai trò, xoá Thành viên, "Chuyển quyền Chủ hộ" (Chủ hộ). FR-6; HV-21. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-21)
UX-DR162: **S23 Cài đặt Hộ** — Hộ › Cài đặt Hộ / Household & members: ngày bắt đầu Kỳ + ngày đầu tuần, Carry-over, bật/tắt Danh mục con, Tiền tệ phụ + tỷ giá. Chủ hộ sửa; Người ghi xem chỉ đọc `[ASSUMPTION]`. FR-11, FR-12, FR-23, FR-54; HV-4, HV-9. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §State Patterns › Người ghi)
UX-DR163: **S24 Tài khoản tiền** — Hộ › Tài khoản tiền / Money accounts (màn con của tab Hộ). Biểu đồ tài sản ròng ở đầu, nhóm, tổng, sắp xếp, nhóm "Đã ẩn (N)", lối vào Tài khoản tiền đã xoá ở cuối. Chủ hộ: sắp xếp, tạo/đổi tên nhóm, tạo/sửa; Người ghi/Người xem chỉ xem (trừ Quỹ riêng của mình). Quỹ riêng của người khác không có dòng, không vào tổng. Medium: hai cột. FR-7, FR-10, FR-13; HV-15. Phase P1. Mockup: `mockups/key-money-accounts-mobile.html`. (EXPERIENCE §Danh mục bề mặt, HV-15) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.18, 4.19: gốc của tab Tài khoản; "+" và ⋮ trên thanh trên thay nút lớn; hàng tài sản ròng thu gọn (UX-DR440, UX-DR442).
UX-DR164: **S25 Form Tài khoản tiền** — Mọi loại, kể cả Quỹ và thẻ; chọn loại trước, form đổi theo loại; công tắc "Quỹ nhận mặc định" cho Quỹ riêng. Điểm vào: S24, S29. Màn sửa toàn phần (không bottom-nav). Chủ hộ với mọi loại; Người ghi chỉ Quỹ riêng của mình. FR-7, FR-9, FR-10, FR-11, FR-13, FR-50; HV-3, HV-15, HV-19. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-15, HV-19)
UX-DR165: **S26 Chi tiết Tài khoản tiền** — Chạm dòng ở S24 hoặc Số dư trên Home. Bộ chuyển Ngày / Tháng / Năm; "Điều chỉnh số dư" (chỉ Chủ hộ). Chuyển khoản vào/ra Quỹ riêng của người khác vẫn tính vào Số dư phía này. FR-7, FR-8; HV-18. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-15, HV-18, UJ-3)
UX-DR166: **S27 Chi tiết thẻ tín dụng** — Biến thể của S26 cho thẻ: Dư nợ, Số phải trả, nút "Trả", khối Thẻ chỉ đọc, Trả góp đang chạy (Gắn / Sửa / Tất toán sớm), Giao dịch gần đây. FR-9, FR-53; HV-1, HV-15 › S27. Phase P1. Mockup: `mockups/key-credit-card-mobile.html`. (EXPERIENCE §Danh mục bề mặt, HV-15, UJ-3 bước 6–7)
UX-DR167: **S28 Tài khoản tiền đã xoá** — Lối vào cuối S24 (mobile/desktop); khôi phục được; Chuyển khoản với phía còn dùng vẫn hiện. FR-7; HV-15. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §State Patterns)
UX-DR168: **S29 Quỹ** — Hộ › Quỹ / Funds: Quỹ chung + Quỹ riêng của chính mình (không bao giờ Quỹ riêng của người khác); nhóm "Đã lưu trữ (N)"; "Tạo Quỹ" (Chủ hộ: Chung/Riêng; Người ghi: Riêng). Trống: "Chưa có Quỹ" + "Tạo Quỹ". FR-13; HV-19. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-19, §State Patterns) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.18, 4.19: đoạn Quỹ của tab Tài khoản; "+" trên thanh trên, trạng thái trống giữ "Tạo Quỹ" (UX-DR437, UX-DR442).
UX-DR169: **S30 Danh mục** — Hộ › Danh mục / Categories: hai cấp; tạo, sửa, ẩn, sắp xếp (chế độ Sắp xếp). Chủ hộ quản lý; Người ghi không có nút quản lý. Danh mục con tắt (S23) thì bộ chọn chỉ có cấp cha. FR-12. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §Bề mặt kiểu cài đặt)
UX-DR170: **S31 Mẫu giao dịch + form Mẫu** — Hộ › Mẫu; *Sửa* trên hàng Mẫu ở Home; desktop Settings › Templates. Form như S11 nhưng số tiền tuỳ chọn; tab Chuyển khoản không có Danh mục. Chủ hộ, Người ghi tạo được. Người khác không chọn được "Quỹ riêng của <tên>" làm Đích `[ASSUMPTION — UX-Q21]`; Mẫu dùng Quỹ riêng chỉ chủ Quỹ thấy. FR-16; HV-20. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §Bề mặt kiểu cài đặt, §Quyền riêng tư)
UX-DR171: **S32 Giao dịch định kỳ** — Hộ › Giao dịch định kỳ / Settings › Recurring: danh sách, form, Lần lặp sắp tới, "Sửa lần này" / "Bỏ qua lần này". Chủ hộ, Người ghi tạo được. Người khác không chọn Quỹ riêng của người khác làm Đích `[ASSUMPTION — UX-Q21]`. FR-17; UJ-5. Phase P1 (nhắc trước ngày là FR-28, P2). Mockup: không. (EXPERIENCE §Danh mục bề mặt, UJ-5)
UX-DR172: **S33 Thùng rác** — Hộ › Thùng rác / Settings › Trash: Giao dịch đã xoá giữ 30 ngày, mỗi dòng "Còn N ngày để khôi phục"; khôi phục từng dòng hoặc chọn nhiều `[ASSUMPTION]`. FR-14. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §Bề mặt kiểu cài đặt, §State Patterns)
UX-DR173: **S34 Cài đặt (theo Người dùng)** — Hộ › Cài đặt / Settings; một danh sách nhóm theo thứ tự: Bảo mật (khoá PIN/sinh trắc, thời gian hỏi lại) · Ngôn ngữ · Hiển thị (sáng/tối, màu Thu/Chi, màn mở đầu của Sổ, độ trong suốt widget — chỉ Android, ẩn trên web; "Cỡ chữ" 100–200%) · Nhắc ghi sổ · Xoá gợi ý ghi chú · Dữ liệu (Nhập, Xuất Excel, Xuất JSON) · Giới thiệu & pháp lý (chính sách bảo mật, rút lại đồng ý) · Tài khoản (email đăng nhập, Đăng xuất, Xoá tài khoản). Desktop thêm Templates, Recurring, Trash. Ngôn ngữ, sáng/tối, màu Thu/Chi áp ngay, không tải lại. FR-1, FR-2, FR-16, FR-22, FR-25, FR-31, FR-43, FR-56, CR-1, CR-2. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt › Nội dung S34, §Bề mặt kiểu cài đặt, §Responsive & Platform) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.18, 4.19: mở từ ⚙ › Cài đặt (desktop: Hộ và Cài đặt › Cài đặt); mỗi mục là `settings-row`; Mẫu, Định kỳ, Thùng rác không còn trong Cài đặt trên desktop (UX-DR441, UX-DR443). **[Sửa 08/12/2026, thông báo chung]** Story 12.9 thêm nhóm "Thông báo" sau Ghi nhanh: công tắc "Thông báo từ OurMoney" (UX-DR446); thêm FR-61. **[Sửa 10/12/2026, Sprint Change Proposal 10/12/2026]** Story 4.21 thêm hàng "Màu icon danh mục" trong Hiển thị, ngay sau "Chủ đề màu" (UX-DR454).
UX-DR174: **S35 Trình nhập** — Cài đặt › Nhập / Settings › Import; nguồn Money Manager hoặc Excel theo mẫu: xem trước, ánh xạ, dòng lỗi, tiến độ, danh sách việc khai lại. Chỉ Chủ hộ thấy mục Nhập `[ASSUMPTION]`. Cần mạng (nút tắt kèm lý do khi offline). FR-30, FR-57; UJ-1, HV-2, HV-20. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-2, §State Patterns › Nhập file)
UX-DR175: **S36 Hộp thoại đăng xuất** — Cài đặt › Tài khoản › Đăng xuất (mobile); Settings / menu người dùng cuối sidebar (desktop). Nêu số Giao dịch chưa đồng bộ; "Đồng bộ rồi đăng xuất" / "Huỷ"; không bao giờ âm thầm xoá thay đổi chưa đồng bộ. FR-1. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, §State Patterns, §Đồng bộ & offline)
UX-DR176: **S37 Luồng xoá tài khoản (hai bước)** — Cài đặt › Tài khoản › Xoá tài khoản, tối đa 3 chạm từ Home (Hộ › Cài đặt › Xoá tài khoản); desktop ở Settings. FR-31, CR-1, CR-10; HV-21. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-21) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: 3 chạm là ⚙ › Cài đặt › Xoá tài khoản; desktop ở Hộ và Cài đặt › Cài đặt (UX-DR443).
UX-DR177: **S38 Widget Android: ghi nhanh** — Màn hình chính Android; không có trên web/desktop. Nút Chi, Thu, Chuyển khoản nội bộ + hàng Mẫu tuỳ chọn. Người xem / Người ghi tạm khoá: không có nút ghi. FR-22; HV-14. Phase P1 (Android; widget iOS P3). Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-14)
UX-DR178: **S39 Widget Android: tổng** — Màn hình chính Android: Thu, Chi, Còn lại của Kỳ hiện tại theo quyền xem; không hiện Quỹ riêng của người khác; khoá app bật → không hiện số. FR-22; HV-14. Phase P1 (Android). Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-14)
UX-DR179: **S40 Thông báo nhắc ghi sổ** — Thông báo hệ thống (Android) / thông báo trình duyệt (web); chạm → S11 (qua S6 nếu khoá bật); không chứa số tiền, tên Tài khoản tiền/Quỹ. Chủ hộ, Người ghi. FR-56; HV-13. Phase P1. Mockup: không. (EXPERIENCE §Danh mục bề mặt, HV-13)

##### 5. Component Patterns (hành vi)

UX-DR180: Mọi thành phần tương tác có vùng chạm ≥ 48dp và hiện `{components.focus-ring}` khi nhận tiêu điểm bàn phím. (EXPERIENCE §Component Patterns)
UX-DR181: `top-app-bar` (mobile): màn cấp 1 có household-switcher + chip Vai trò (chip xuống dòng ở cỡ chữ lớn); màn con có nút quay lại + tiêu đề, không có switcher; S11 có ✕ + tiêu đề "Giao dịch mới" hoặc "Mẫu: <tên Mẫu>" khi mở từ Mẫu. (EXPERIENCE §Component Patterns)
UX-DR182: `bottom-nav`: 5 ô, ô giữa [+]; chạm tab đang mở → cuộn về đầu `[ASSUMPTION]`; thay bằng batch-action-bar khi đang chọn nhiều; Người xem 4 ô; mục đang chọn đọc "đã chọn". (EXPERIENCE §Component Patterns) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: ô thứ năm là Tài khoản; đọc "Tài khoản, tab 5 trên 5" (UX-DR442). **[Sửa 31/12/2026]** Từ Story 24.15: 5 ô Sổ · Báo cáo · [+] · Tài khoản · Cài đặt.
UX-DR183: `sidebar-nav` (expanded): là landmark điều hướng; mục đang mở có `aria-current`; dưới household-switcher là nút "+ Ghi giao dịch" (UX-DR423); cuối có "N thay đổi chờ đồng bộ" (ẩn khi 0) + người dùng (menu: Đăng xuất, Phím tắt). (EXPERIENCE §Component Patterns) **[Sửa 31/12/2026]** Từ Story 24.15: các mục là Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt.
UX-DR184: `fab-record`: mở S11 tab Chi, ngày giờ = bây giờ, Tài khoản tiền = lần dùng gần nhất `[ASSUMPTION]`; không hiện với Người xem. (EXPERIENCE §Component Patterns)
UX-DR185: `role-chip`: chỉ đọc; nói vì sao một nút không có (FR-5); đổi ngay khi Vai trò đổi. (EXPERIENCE §Component Patterns)
UX-DR186: `offline-banner`: "Offline · sẽ đồng bộ khi có mạng" ở đầu nội dung mọi màn; không chặn thao tác; thông báo một lần khi mất mạng và khi có mạng lại ("Đã có mạng"); có biến thể cảnh báo cho Safari iPhone. (EXPERIENCE §Component Patterns)
UX-DR187: `period-selector` (Sổ, Báo cáo tab Báo cáo/Ngân sách, S14): `‹ khoảng ›` lùi/tiến; chạm nhãn mở bottom-sheet "Khoảng báo cáo": Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn (FR-24), hàng đang chọn có dấu check; ở Sổ theo cách xem; lướt trái/phải để đổi khoảng ở Sổ và S26/S27 (Story 24.14); Home không có bộ chọn này. (EXPERIENCE §Component Patterns)
UX-DR188: `view-switcher` (Sổ): Ngày · Lịch · Tuần · Tháng · Tổng kết · Notes; mở lần đầu ở màn mở đầu Người dùng chọn (I); cuộn ngang trên compact. (EXPERIENCE §Component Patterns)
UX-DR189: `summary-card` (Period card, Tổng kết, "Tổng của kết quả", Báo cáo, thẻ theo Tài khoản tiền): luôn ghi phạm vi "Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi"; trên mọi thẻ FR-13 nêu (tổng Sổ, Period card, Báo cáo, Ngân sách, widget tổng) luôn ghi "Không gồm Quỹ riêng của người khác" kể cả khi Hộ không có Quỹ riêng; Carry-over không thuộc thành phần này (chỉ Sổ › Ngày, Lịch, Tổng kết). (EXPERIENCE §Component Patterns; FR-24, FR-50, FR-13)
UX-DR190: Thẻ theo Tài khoản tiền (S14): **một** thẻ năm ô Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra (mỗi ô kèm ngày hoặc số Giao dịch) + Số dư cuối lớn + dòng công thức FR-7; phí nằm trong Chi ("11 Giao dịch + 1 phí chuyển khoản"); Chuyển khoản tính như Chi đếm ở Chi `[ASSUMPTION — UX-Q14]`. (EXPERIENCE §Component Patterns)
UX-DR191: `transaction-row`: dòng 1 Danh mục (hoặc "Nguồn → Đích") + tag/pill + số tiền có dấu; dòng 2 ghi chú; dòng 3 Tài khoản tiền · Người tạo · giờ (Chuyển khoản bỏ Tài khoản tiền). Người tạo đã xoá tài khoản → "Thành viên cũ"; người đã rời Hộ giữ tên. Phí là dòng phụ "Phí −3.300 ₫" dưới số tiền của chính dòng Chuyển khoản, không có dòng Chi "Phí" riêng (UX-Q25 đã đóng). Không có Danh mục/Quỹ trên dòng Chuyển khoản. Chạm → S12; nhấn giữ hoặc "Chọn" → chọn nhiều. Biến thể: Chuyển khoản + phí, Tính như Chi, Hoàn, Thu âm, Điều chỉnh, Sắp tới, ảnh, Quỹ riêng, bị từ chối, bản sửa không được giữ. (EXPERIENCE §Component Patterns)
UX-DR192: `pending-pill`: chỉ trên **máy của người ghi**; chữ + biểu tượng tĩnh; biến mất khi đồng bộ xong, không có hoạt ảnh "đã xong". (EXPERIENCE §Component Patterns)
UX-DR193: `private-fund-badge`: người khác thấy "Quỹ riêng của Lan" (khoá), không chạm được; chủ Quỹ thấy tên Quỹ ở dòng tên + badge khoá "Quỹ riêng" thay dòng loại (Home › Số dư, S24, S29). (EXPERIENCE §Component Patterns)
UX-DR194: `quick-record-button` (Home, "+ Ghi khoản chi" · "+ Thu" · "⇄ Chuyển khoản"): mở S11 đúng tab (expanded: hộp thoại `record-form-panel`); là nút, không có trạng thái "đang chọn"; ẩn với Người xem, Người ghi tạm khoá. (EXPERIENCE §Component Patterns)
UX-DR195: Hàng Mẫu (`template-chip`, Home): cuộn ngang (có nút ‹ › trên expanded); chip = tên Mẫu + dòng phụ "số tiền · Tài khoản tiền" (bỏ số tiền nếu Mẫu không có); chạm → S11 điền sẵn, tiêu điểm ở ô số tiền; Mẫu có số tiền → Lưu bật ngay; *Sửa* → S31; ẩn với Người xem; Mẫu dùng Quỹ riêng chỉ hiện cho chủ Quỹ. (EXPERIENCE §Component Patterns) **[Sửa 31/12/2026]** Từ Story 24.15: hàng Mẫu ở đầu S11 khi ghi mới, chip chỉ có icon và tên, không còn *Sửa*; chạm Mẫu điền form đang mở.
UX-DR196: `filter-chip` (Sổ, S14): đúng thứ tự Tài khoản tiền (chọn nhiều, hoặc theo loại, ví dụ "Mọi Quỹ") · Danh mục · Người tạo · Tag · Loại · Khoảng thời gian (mặc định "Cả Kỳ"); không có chip Quỹ; chip là nút mở menu chọn nhiều; chip đang lọc có nút ✕ riêng; AND giữa các chip. (EXPERIENCE §Component Patterns; FR-25)
UX-DR197: "Tổng của kết quả" (Sổ: summary-card trên nhóm ngày; S14: dải chân bảng): khi có tìm/lọc hiện "N Giao dịch khớp" + Thu, Chi, Còn lại của kết quả (không gồm Carry-over) + "Chọn tất cả kết quả" + chú thích phạm vi; thông báo "N Giao dịch khớp" sau khi bộ lọc ổn định. (EXPERIENCE §Component Patterns; FR-52)
UX-DR198: `batch-action-bar`: hiện khi ≥ 1 dòng được chọn: "Đã chọn N" + Đổi ngày · Ghi chú · Tài khoản tiền · Danh mục · Tag · Xoá; compact thay chỗ bottom-nav, hai hàng (✕ + "Đã chọn N" / sáu hành động); thông báo "Đã chọn N" khi số đổi. (EXPERIENCE §Component Patterns; HV-7)
UX-DR199: `checkbox` bị tắt (Chuyển khoản vào/ra Quỹ riêng của người khác) vẫn nhận tiêu điểm và đọc lý do; lý do cũng hiện dưới meta của dòng: "Không sửa hàng loạt được Giao dịch có Quỹ riêng của Lan". (EXPERIENCE §Component Patterns; FR-52)
UX-DR200: `button-primary`: tối đa một nút chính mỗi màn; nhãn ghi rõ việc ("Lưu · 392.000 ₫", "Trả 2.500.000 ₫", "Nhập 1.204 dòng"); chưa hợp lệ → tắt, dòng lý do ngay dưới, lý do là gợi ý đọc, nút vẫn nhận tiêu điểm. (EXPERIENCE §Component Patterns)
UX-DR201: `confirm-dialog` (xoá, sửa hàng loạt, đổi cài đặt tính lại báo cáo, xoá tài khoản, bỏ form chưa lưu): nêu số lượng + hậu quả + khôi phục được không; luôn có Huỷ; tiêu điểm đầu ở Huỷ với hành động phá huỷ `[ASSUMPTION]`; giữ tiêu điểm trong hộp thoại; đóng → tiêu điểm về nút mở; xoá tài khoản/Hộ hai bước. (EXPERIENCE §Component Patterns; FR-31)
UX-DR202: `bottom-sheet` / `picker-sheet`: đóng bằng vuốt xuống, chạm scrim, Back hoặc nút "Đóng" chạm được; giữ tiêu điểm bên trong khi mở. (EXPERIENCE §Component Patterns)
UX-DR203: `snackbar` (sau Lưu, Xoá, sửa hàng loạt): một câu trạng thái, thông báo lịch sự cho trình đọc màn hình, tự ẩn sau 4 giây `[ASSUMPTION]`, không chứa hành động bắt buộc. (EXPERIENCE §Component Patterns)
UX-DR204: `toggle-switch`: đổi ngay; công tắc làm tính lại báo cáo (Carry-over, Chuyển khoản tính như Chi) → confirm-dialog trước; công tắc loại Giao dịch điều chỉnh trong Báo cáo giữ theo phiên xem `[ASSUMPTION]`; đọc "bật"/"tắt". (EXPERIENCE §Component Patterns)
UX-DR205: `day-group-header` (Sổ › Ngày, S26, S27): heading ngày kiểu Money Manager + Thu/Chi của ngày có dấu (S26/S27: Tiền vào / Tiền ra + Số dư cuối ngày); Thành viên được ghi chạm để ghi ngày đó (UX-DR426); Ghi chú theo ngày (`day-note-card`) ngay dưới, không mở từ tiêu đề. (EXPERIENCE §Component Patterns; FR-55)
UX-DR206: `carry-over-row` (Sổ › Ngày, Lịch, Tổng kết): "Chuyển từ Kỳ trước"; không phải Giao dịch, không chạm được, không có trong Báo cáo/Ngân sách/Tuần/Tháng. (EXPERIENCE §Component Patterns; FR-54)
UX-DR207: `calendar-cell` (Sổ › Lịch): chạm ô → cách xem Ngày ở ngày đó `[ASSUMPTION, theo MM]`; hành vi đọc ở §Accessibility. `period-row` (Sổ › Tuần, Tháng): chạm dòng → cách xem Ngày lọc theo khoảng đó `[ASSUMPTION]`. (EXPERIENCE §Component Patterns)
UX-DR208: `account-group-header` + `account-card` (S24, Home): tiêu đề nhóm + tổng nhóm (âm: `−`, chữ Chi); thu gọn/mở theo từng Người dùng, đọc "đã mở"/"đã thu gọn"; thẻ: tên + dòng loại + Số dư, tag "Không tính vào tổng", "Tính như Chi"; chạm → S26 (thẻ tín dụng → S27). (EXPERIENCE §Component Patterns; FR-7, FR-50)
UX-DR209: `net-worth-chart` (đầu S24): một điểm mỗi Kỳ; tài sản ròng, tổng tài sản, tổng nợ; dòng tóm tắt bằng chữ (giá trị hôm nay + chênh lệch so với Kỳ trước); không nhãn trục tung — giá trị ở chú giải và "Xem dạng bảng"; chú thích "Chỉ gồm Tài khoản tiền bật Tính vào tổng. Không gồm Quỹ riêng của người khác." (EXPERIENCE §Component Patterns; FR-10)
UX-DR210: `chart-frame` / `budget-bar` (S16, S17, S18, Tổng kết): một dòng tóm tắt bằng chữ + nút "Xem dạng bảng"; chạm phân đoạn hay chú giải mở cùng nội dung; vượt Ngân sách hiện bằng màu Chi **và** chữ. (EXPERIENCE §Component Patterns)
UX-DR211: `primary-tabs` (Báo cáo): Báo cáo · Xu hướng · Ngân sách; đổi tab không đổi khoảng đang xem `[ASSUMPTION]`; mỗi tab là vùng nội dung có tiêu đề; đọc "tab, 1 trên 3, đã chọn". (EXPERIENCE §Component Patterns)
UX-DR212: `segmented-tabs` (S16): Danh mục · Tài khoản tiền · Quỹ · Người tạo đúng thứ tự; tab Danh mục có bộ chuyển **Chi · Thu** (mặc định Chi); chạm hàng Danh mục → mở/gập Danh mục con (đọc "đã mở"/"đã gập"); "Xem xu hướng" trong hàng đã mở → tab Xu hướng lọc theo Danh mục đó; tab Quỹ bốn cột Thu · Chi · Nạp vào · Rút ra. (EXPERIENCE §Component Patterns; FR-24)
UX-DR213: `empty-state`: một câu nói danh sách là gì + tối đa một hành động theo Vai trò. `skeleton`: theo bố cục thật, không spinner toàn màn. (EXPERIENCE §Component Patterns)

##### 6. S11 Form Giao dịch

UX-DR214: Bố cục S11: compact/medium là màn toàn phần có thanh Lưu dính đáy, không bottom-nav; expanded là `{components.record-form-panel}` (ngăn bên, mở từ bảng thì không rời bảng). Ở ngang (compact cao thấp): bàn phím số bên phải, các trường bên trái. (EXPERIENCE §S11 Form Giao dịch, §Accessibility Floor › Vùng chạm)
UX-DR215: Loại: `type-selector` Chi / Thu / Chuyển khoản; đổi loại giữ số tiền, ngày, ghi chú; xoá Danh mục khi không hợp loại. (EXPERIENCE §S11)
UX-DR216: Thứ tự trường Thu/Chi: số tiền → Danh mục → Tài khoản tiền → Ngày giờ → Ghi chú (+ chip Tag, Ảnh) → trường điều kiện thu gọn. Tab Chuyển khoản: số tiền → Nguồn → ⇄ → Đích → Ngày giờ → Ghi chú → Phí → (Tỷ giá, Số tiền đích khi khác tiền tệ). Mỗi trường một hàng rộng hết (Danh mục và Tài khoản tiền xếp dọc); mọi trường có nhãn hiện cố định. (EXPERIENCE §S11)
UX-DR217: Picker Danh mục: `picker-sheet` lưới cha → danh sách con, có hàng "Chỉ <cha>"; Danh mục con tắt (S23) → chỉ cấp cha; Danh mục đã ẩn không có. (EXPERIENCE §S11; FR-12)
UX-DR218: Picker Tài khoản tiền: theo nhóm, mỗi hàng tên + Số dư; Quỹ nằm trong nhóm của nó; đã ẩn / đã lưu trữ / đã xoá không có. Chỉ ở **Đích** Chuyển khoản: nhóm cuối "Quỹ riêng của Thành viên khác", mỗi Thành viên một hàng "Quỹ riêng của Lan", dòng phụ "Ẩn tên Quỹ và Số dư". Ở Đích, Tài khoản tiền đang là Nguồn hiện nhưng tắt, đọc lý do "Đang là Nguồn" `[ASSUMPTION câu chữ]`. Đóng bằng "Đóng", scrim hoặc Back. (EXPERIENCE §S11; FR-7, FR-13, HV-17)
UX-DR219: Ngày giờ: `date-time-field` mặc định bây giờ; ‹ › lùi/tiến một ngày; chạm giá trị mở bộ chọn của hệ thống. (EXPERIENCE §S11)
UX-DR220: Ghi chú: text-field nhiều dòng + `note-suggestion` (HV-16); ↑/↓ chọn gợi ý, Enter điền, Esc đóng danh sách. (EXPERIENCE §S11)
UX-DR221: Tag, Ảnh: `input-chip` thu gọn cạnh nhau, một chạm để mở, không tính vào 3 thao tác; Ảnh dùng `photo-thumb` (HV-12). (EXPERIENCE §S11)
UX-DR222: Trường điều kiện (`collapsible-field`, mặc định thu gọn, có dòng tóm tắt; mở không lấy tiêu điểm khỏi trường đang gõ): **Trả góp** khi Tài khoản tiền là thẻ tín dụng (HV-1); **Tỷ giá** khi Tài khoản tiền dùng Tiền tệ phụ (HV-4); **Số tiền đích** khi Chuyển khoản khác tiền tệ (HV-4). (EXPERIENCE §S11)
UX-DR223: Phí (tab Chuyển khoản): ô "Số tiền phí" là ô số tiền thường (không mở bàn phím số riêng của form); ô "Danh mục phí" mặc định "Phí" (FR-14), đổi được; chú thích "Ghi là khoản Chi của <Nguồn>"; tóm tắt khi thu gọn "Phí 3.300 ₫ · Phí". (EXPERIENCE §S11; FR-14)
UX-DR224: Nút Lưu: nhãn ghi số tiền đã hiểu "Lưu · 392.000 ₫"; thanh Lưu dính đáy trong tầm ngón cái, nằm ngay trên bàn phím số khi bàn phím mở; sau Lưu: form đóng, snackbar + thông báo trạng thái, tiêu điểm về nút đã mở form, dòng mới có pill nếu offline. (EXPERIENCE §S11, §Accessibility Floor › Tiêu điểm)
UX-DR225: Bỏ giữa chừng: Back / Esc / ✕ khi đã nhập gì đó → confirm-dialog "Bỏ Giao dịch này?" (Bỏ / Tiếp tục sửa); Esc đóng lớp trong cùng trước (danh sách gợi ý, picker) rồi mới tới form. (EXPERIENCE §S11)
UX-DR226: Bản nháp: form đang mở được giữ trên máy khi app khoá, chuyển app, web tải lại hay Android dừng app; mở lại → khôi phục đúng trường với dòng "Đã khôi phục bản nháp chưa lưu" `[ASSUMPTION]`; xoá bản nháp khi Lưu, Bỏ hoặc Đăng xuất. (EXPERIENCE §S11 › Bản nháp)
UX-DR227: Offline trên S11: chỉ có offline-banner trung tính dưới thanh trên, không bao giờ là pill amber trên form; Lưu vẫn bật. (EXPERIENCE §S11)
UX-DR228: S11 khi Hộ chưa có Tài khoản tiền / Danh mục và khi Người ghi bị hạ Vai trò lúc form đang mở: theo §8 State (Trống: Hộ mới; Vai trò đổi khi đang mở). (EXPERIENCE §S11)

##### 7. Interaction Primitives

UX-DR229: Ô số tiền — đơn vị là **đồng**: gõ `350000` = 350.000 ₫; có phím `000` để gõ nhanh. (EXPERIENCE §Interaction Primitives › Ô số tiền; FR-16, FR-45, FR-11)
UX-DR230: Ô số tiền tự tính `+ − × ÷`, nhân chia trước, cộng trừ sau; dòng kết quả "= 392.000 ₫" (`350000+42000`). (EXPERIENCE §Interaction Primitives › Ô số tiền)
UX-DR231: Ô số tiền nhận dấu **− ở đầu** để ghi số âm (hoàn tiền): "= −25.000 ₫". (EXPERIENCE §Interaction Primitives › Ô số tiền; FR-14)
UX-DR232: VND: cả `.` và `,` là phân cách hàng nghìn; tiền tệ có thập phân theo FR-45, thêm phím dấu thập phân theo Ngôn ngữ giao diện. (EXPERIENCE §Interaction Primitives › Ô số tiền)
UX-DR233: Gõ phép tính ngay sau một phép tính → thay phép tính trước `[ASSUMPTION, theo MM]`; nhấn giữ ⌫ xoá hết `[ASSUMPTION]` và có nút "Xoá hết" trong menu ô (không phụ thuộc nhấn giữ); lưu số đã hiểu, không lưu biểu thức `[ASSUMPTION]`. (EXPERIENCE §Interaction Primitives › Ô số tiền)
UX-DR234: Bàn phím vật lý (mọi nền tảng): chữ số, `+ − * / x`, `,` `.`, Backspace gõ thẳng vào ô; trên màn cảm ứng không mở bàn phím hệ thống; ô vẫn là ô nhập sửa được với công nghệ hỗ trợ. (EXPERIENCE §Interaction Primitives › Ô số tiền)
UX-DR235: Lỗi biểu thức: `field-error` thay dòng kết quả, Lưu tắt với cùng lý do, thông báo lịch sự sau khi ngừng gõ ~1 giây (không đọc từng phím). Các trường hợp: Trống (không báo lỗi, Lưu tắt "Nhập số tiền"); kết thúc bằng phép tính ("Chưa xong — bỏ dấu + ở cuối hoặc gõ tiếp"); bắt đầu bằng `+ × ÷` ("Không thể bắt đầu bằng ×"); chia cho 0 ("Không chia được cho 0"); kết quả 0 ("Số tiền phải khác 0" `[ASSUMPTION]`); vượt giới hạn ("Số tiền quá lớn" `[ASSUMPTION giới hạn]`); quá số chữ số thập phân ("US$ chỉ có 2 chữ số sau dấu phẩy"); kết quả lẻ ở VND ("= 33.333 ₫ (đã làm tròn)", cảnh báo không chặn `[ASSUMPTION — UX-Q12]`). Mỗi câu có bản tiếng Anh tương ứng. (EXPERIENCE §Interaction Primitives › trạng thái lỗi)
UX-DR236: Đổi chiều Chuyển khoản: `swap-button` giữa Nguồn và Đích, một chạm, đọc "Đổi chiều Nguồn và Đích"; khác tiền tệ: đổi cả hai số tiền và đảo tỷ giá `[ASSUMPTION]`; phí đi theo Nguồn mới; Đích là Quỹ riêng của người khác → nút tắt, vẫn nhận tiêu điểm, lý do "Không chuyển ra từ Quỹ riêng của người khác". (EXPERIENCE §Interaction Primitives › Đổi chiều; FR-14, FR-13)
UX-DR237: Vào chế độ chọn nhiều bằng: nhấn giữ một dòng, **hoặc** "Chọn" trong menu ⋮ của Sổ, **hoặc** hành động tuỳ chỉnh "Chọn nhiều" trên mỗi dòng cho trình đọc màn hình; expanded: cột ô chọn luôn hiện. Menu ⋮ của Sổ (compact) chỉ chứa "Chọn" và "Xuất"; Notes chỉ mở qua cách xem `[ASSUMPTION]`. (EXPERIENCE §Interaction Primitives › Chọn nhiều; FR-52)
UX-DR238: Khi có tìm/lọc, "Chọn tất cả kết quả" chọn cả dòng chưa cuộn tới; Chuyển khoản vào/ra Quỹ riêng của người khác có ô chọn tắt kèm lý do; thoát chế độ chọn bằng ✕ trên batch-action-bar, Back hoặc Esc. (EXPERIENCE §Interaction Primitives › Chọn nhiều; FR-52)
UX-DR239: Nhấn giữ trên dòng Giao dịch = chọn nhiều; Sao chép nằm ở menu S12; không có hành động nào **chỉ** làm được bằng nhấn giữ, kéo hay vuốt. (EXPERIENCE §Interaction Primitives › Nhấn giữ; FR-51)
UX-DR240: Sắp xếp (Tài khoản tiền, nhóm, Danh mục): chế độ "Sắp xếp" có tay kéo **và** nút "Lên" / "Xuống" (hoặc menu "Di chuyển tới…") trên mỗi hàng. (EXPERIENCE §Interaction Primitives › Sắp xếp)
UX-DR241: Lọc và tìm: ô tìm theo ghi chú (cả Ghi chú theo ngày); chip theo AND; tổng của kết quả cập nhật ngay; bộ lọc giữ khi chuyển cách xem trong Sổ, không giữ khi rời Sổ `[ASSUMPTION]`. (EXPERIENCE §Interaction Primitives › Lọc và tìm; FR-25)
UX-DR242: Điều hướng thời gian: period-selector lùi/tiến; lướt trái/phải ở Sổ và S26/S27 trên compact/medium (Story 24.14); Lịch: chạm ngày → Ngày ở ngày đó; Tuần/Tháng: chạm dòng → Ngày lọc theo khoảng đó. (EXPERIENCE §Interaction Primitives › Điều hướng thời gian)
UX-DR243: Không dùng: kéo để làm mới (dữ liệu tự cập nhật, NFR-2); vuốt dòng để xoá `[ASSUMPTION]`; chuông thông báo trong app (nhắc định kỳ và cảnh báo Ngân sách là P2, FR-28, FR-29); hoạt ảnh chúc mừng. (EXPERIENCE §Interaction Primitives › Không dùng)
UX-DR244: Desktop — bố cục bàn phím: landmark điều hướng (sidebar), nội dung chính, vùng phụ là ngăn form; Tab đầu tiên là link "Bỏ qua tới bảng Giao dịch"; trong sidebar: household-switcher → "+ Ghi giao dịch" → các mục điều hướng; thứ tự trong Book: nút đầu trang (Xuất · Chuyển khoản · Giao dịch mới; `book-header-actions`, UX-DR424) → khoảng → ô tìm → chip lọc → thẻ tóm tắt theo Tài khoản tiền → thanh chọn nhiều (khi có) → bảng → dải "Tổng của kết quả"; thứ tự đọc trùng thứ tự hiển thị. (EXPERIENCE §Interaction Primitives › Bàn phím trên desktop) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.14: thứ tự trong Book: nút đầu trang → khoảng → ô tìm → "Bộ lọc (n)" → chip đang lọc → dải tổng / thẻ theo Tài khoản tiền → thanh chọn nhiều → bảng; dải "Tổng của kết quả" ở trên bảng (UX-DR433). Từ Story 4.15: Home hai cột đọc hết cột trái rồi cột phải (UX-DR435).
UX-DR245: Desktop — `book-table`: bảng dữ liệu thật có tiêu đề cột; **một** điểm Tab vào bảng; ↑/↓ giữa hàng; Home/End hàng đầu/cuối; PageUp/PageDown; tiêu điểm theo cả hàng, hàng đọc thành một câu, ô đọc kèm tiêu đề cột khi duyệt theo ô; Space bật/tắt ô chọn; Enter mở S12 trong ngăn bên; Esc bỏ chọn tất cả; ô chọn ở tiêu đề chọn các hàng đã tải và đọc "Đã chọn N". (EXPERIENCE §Bàn phím trên desktop)
UX-DR246: Desktop — batch-action-bar xuất hiện ngay trên bảng khi ≥ 1 hàng được chọn; Shift+Tab từ bảng tới nó; đọc "Đã chọn N". (EXPERIENCE §Bàn phím trên desktop)
UX-DR247: Desktop — chip lọc: Enter/Space mở menu, ↑/↓ di chuyển, Space chọn/bỏ, Esc đóng và trả tiêu điểm về chip; ✕ là nút riêng "Xoá bộ lọc <trường>". (EXPERIENCE §Bàn phím trên desktop)
UX-DR248: Desktop — form ghi (record-form-panel): gõ thẳng vào ô số tiền kể cả phép tính; Enter = Lưu khi tiêu điểm không ở ô ghi chú nhiều dòng; Ctrl/Cmd+Enter = Lưu ở mọi trường; Esc đóng lớp trong cùng trước, form có dữ liệu → "Bỏ Giao dịch này?"; sau Lưu hàng mới nằm đúng thứ tự ngày, nhận tiêu điểm, có nhãn "Vừa thêm" dưới ngày (không tô nền), nhãn mất khi rời Book hoặc tải lại `[ASSUMPTION]`. (EXPERIENCE §Bàn phím trên desktop)
UX-DR249: Desktop — phím tắt `N` = Giao dịch mới, `/` = tìm, chỉ khi tiêu điểm không ở ô nhập; liệt kê ở menu người dùng › Phím tắt `[ASSUMPTION]`. Khi tiêu điểm đổi, phần tử được cuộn hoàn toàn ra khỏi vùng dính (cột số tiền dính, thanh trên, thanh Lưu). (EXPERIENCE §Bàn phím trên desktop)

##### 8. State Patterns

UX-DR250: **Offline, đang ghi** (S11): lưu ngay trên máy; form đóng; snackbar "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng."; dòng mới có pending-pill. (EXPERIENCE §State Patterns)
UX-DR251: **Offline, đang xem** (mọi màn): offline-banner; số liệu từ bộ nhớ máy; mọi cách xem, lọc, báo cáo vẫn chạy. (EXPERIENCE §State Patterns; NFR-1)
UX-DR252: **Offline, cần mạng** (S1, S3, S4, S35, S8): "Cần mạng để đăng nhập / tạo Hộ / nhận Lời mời / nhập file" + "Thử lại"; link mời được giữ để mở lại sau; nút Nhập tắt kèm lý do. (EXPERIENCE §State Patterns)
UX-DR253: **Chờ đồng bộ** (Home, Sổ, S14, sidebar): pill trên từng dòng chỉ ở máy người ghi (ở S14 dưới chữ Loại); Home "N Giao dịch chờ đồng bộ" đầu nội dung, kiểu pending-pill, không chạm được; sidebar "N thay đổi chờ đồng bộ"; Số dư và tổng đã gồm thay đổi chờ đồng bộ `[ASSUMPTION]` (UX-Q13). (EXPERIENCE §State Patterns)
UX-DR254: **Ảnh chờ tải / tải lỗi** (S11, S12): thu nhỏ có nhãn "Chờ tải", tự tải khi có mạng; lỗi: nhãn "Chưa tải được" + "Thử lại" trên ảnh đó, Giao dịch vẫn lưu; vượt giới hạn số ảnh / dung lượng: chặn trước khi thêm và nói giới hạn `[ASSUMPTION số]`. (EXPERIENCE §State Patterns; FR-19)
UX-DR255: **Xung đột sửa offline** (S12, dòng, Home): bản sửa muộn hơn được giữ, không hộp thoại chặn; người có bản sửa không được giữ thấy trên dòng "Bản sửa của bạn không được giữ — xem Lịch sử sửa" (tới khi mở S12) và trên Home "N thay đổi cần xem lại" → danh sách lọc các dòng đó; thông báo một lần. Xoá thắng sửa: "Giao dịch này đã bị xoá trên máy khác" + link Thùng rác. (EXPERIENCE §State Patterns; FR-15)
UX-DR256: **Lần đầu tải (có mạng)** (Home, Sổ, Báo cáo): skeleton theo bố cục thật; không spinner toàn màn. (EXPERIENCE §State Patterns)
UX-DR257: **Web chưa từng mở lúc có mạng**: không ghi offline được; "Cần mạng cho lần mở đầu tiên". (EXPERIENCE §State Patterns; FR-21)
UX-DR258: **Trống: Hộ mới** (Home, Sổ, S11): có Danh mục mặc định nhưng chưa có Tài khoản tiền. Home: Period card số 0; khối Số dư là empty-state "Chưa có Tài khoản tiền" + "Tạo Tài khoản tiền" (Chủ hộ) / "Chủ hộ chưa tạo Tài khoản tiền" (người khác). S11: picker trống có "Tạo Tài khoản tiền" (Chủ hộ: mở S25 rồi quay lại với tài khoản vừa tạo đã chọn; Người ghi: "Tạo Quỹ riêng" hoặc nhờ Chủ hộ); Lưu tắt "Chọn Tài khoản tiền". Sổ: một câu + nút ghi (không có với Người xem). Không có luồng làm quen (FR-32 là P2). (EXPERIENCE §State Patterns)
UX-DR259: **Trống: mọi Danh mục của một loại đã ẩn** (S11): picker "Không có Danh mục Chi đang dùng" + link S30 (Chủ hộ) / "Nhờ Chủ hộ bật lại Danh mục"; Lưu tắt với lý do. (EXPERIENCE §State Patterns)
UX-DR260: **Trống: kết quả lọc** (Sổ, S14): "Không có Giao dịch khớp." + "Xoá bộ lọc". (EXPERIENCE §State Patterns)
UX-DR261: **Trống: Báo cáo không có dữ liệu** (S16, S17): thẻ tóm tắt số 0 + empty-state "Không có Giao dịch trong khoảng này"; ẩn biểu đồ; period-selector vẫn dùng được. (EXPERIENCE §State Patterns)
UX-DR262: **Trống: Ngân sách chưa đặt** (S18, Tổng kết): Chủ hộ "Chưa đặt Ngân sách cho Kỳ này" + "Đặt Ngân sách"; người khác "Chủ hộ chưa đặt Ngân sách". (EXPERIENCE §State Patterns)
UX-DR263: **Trống: Quỹ** (S29): "Chưa có Quỹ" + "Tạo Quỹ" (Chủ hộ: Chung/Riêng; Người ghi: Riêng). (EXPERIENCE §State Patterns)
UX-DR264: **Trống: tài sản ròng < 2 Kỳ** (S24): một điểm + giá trị hiện tại + "Cần ít nhất 2 Kỳ để thấy xu hướng". (EXPERIENCE §State Patterns)
UX-DR265: **Trống: Mẫu / Định kỳ / Thùng rác / Notes** (S31, S32, S33, Notes): một câu nói danh sách là gì + nút tạo nếu Vai trò cho phép. (EXPERIENCE §State Patterns)
UX-DR266: **Lỗi lưu / máy chủ từ chối** (S11, S12, dòng): trên dòng đó gờ lỗi + field-error nêu lý do và cách xử lý; không âm thầm xoá; thông báo một lần "1 thay đổi bị từ chối: <lý do>"; Home gộp vào "N thay đổi cần xem lại". (EXPERIENCE §State Patterns; FR-1)
UX-DR267: **Nhập file** (S35): xem trước từng dòng lỗi kèm lý do, số dòng hợp lệ, không ghi gì tới khi xác nhận; đang nhập: thanh tiến độ xác định "Đang nhập 1.204 / 3.500 dòng", thông báo theo mốc 25%; mất mạng giữa chừng: "Mất mạng khi đang nhập. Chưa có dòng nào được ghi." + "Thử lại" `[ASSUMPTION: nhập là một lần ghi trọn vẹn]`; file sai định dạng: "File không đúng định dạng <nguồn>" + link tải file mẫu. (EXPERIENCE §State Patterns; FR-30, FR-57)
UX-DR268: **Xuất file** (S19): "Đang tạo file…" (tiến độ không xác định); lỗi "Không tạo được file" + "Thử lại"; xuất từ dữ liệu trên máy, chạy cả offline `[ASSUMPTION]`. (EXPERIENCE §State Patterns)
UX-DR269: **Lời mời hết hạn / đã dùng / bị thu hồi / mã sai** (S4): nói rõ lý do + "Hỏi Chủ hộ gửi Lời mời mới"; mã sai: "Mã không đúng hoặc đã hết hạn" + nhập lại. (EXPERIENCE §State Patterns)
UX-DR270: **Bị xoá khỏi Hộ / Hộ bị xoá khi đang mở** (mọi màn): ở lần đồng bộ kế tiếp hiện màn "Bạn không còn trong Hộ <tên>" / "Hộ <tên> đã bị xoá"; còn thay đổi chưa đồng bộ của Hộ đó → nêu số, cho "Xuất ra file" hoặc "Bỏ" `[ASSUMPTION]`, không âm thầm xoá; sau xác nhận xoá dữ liệu Hộ đó khỏi máy, chuyển sang Hộ khác hoặc S3. (EXPERIENCE §State Patterns; FR-1)
UX-DR271: **Vai trò đổi khi đang mở** (mọi màn): giao diện đổi ngay (nút xuất hiện/biến mất, chip đổi), snackbar "Vai trò của bạn giờ là <Vai trò>"; form đang mở (S11, S15, sửa hàng loạt) ở lại với dải "Bạn không còn quyền ghi — không lưu được", Lưu tắt, nội dung giữ tới khi người dùng đóng; thay đổi chưa đồng bộ bị từ chối → "Lỗi lưu"; chuyển quyền Chủ hộ: chip đổi, không gián đoạn. (EXPERIENCE §State Patterns)
UX-DR272: **App bị khoá** (S6): phủ mọi màn; màn đa nhiệm không hiện số tiền; form đang mở giữ nguyên và hiện lại sau mở khoá; widget không hiện số, nút ghi mở form sau khi mở khoá; Quên PIN → đăng nhập lại, giữ dữ liệu chưa đồng bộ. (EXPERIENCE §State Patterns; FR-2, FR-22)
UX-DR273: **Bắt buộc cập nhật** (S7): màn chặn với nút cập nhật; không ghi được; `[ASSUMPTION]` chặn toàn bộ kể cả xem. (EXPERIENCE §State Patterns; FR-36)
UX-DR274: **Người xem (chỉ đọc)** (mọi màn): không có [+], nút ghi nhanh, hàng Mẫu, sửa/xoá/sao chép/chọn nhiều; vẫn xem, tìm, lọc, xuất; nút bị **ẩn**, không hiện mờ `[ASSUMPTION]`. (EXPERIENCE §State Patterns; FR-5, FR-31)
UX-DR275: **Người ghi** (S24, S29, S30, S21, S23): không có nút quản lý Tài khoản tiền, Quỹ chung, Danh mục, Thành viên, cài đặt Hộ; vẫn tạo Quỹ riêng của mình, Mẫu, Giao dịch định kỳ, Ghi chú theo ngày; Cài đặt Hộ hiện chỉ đọc `[ASSUMPTION]`. (EXPERIENCE §State Patterns; FR-5)
UX-DR276: **Quỹ chung chỉ đọc vì vượt giới hạn Gói** (S29, S11): **chỉ từ P3**, không xảy ra ở P1 — không làm trong P1. (EXPERIENCE §State Patterns; PRD §9.1)
UX-DR277: **Đã ẩn / đã lưu trữ** (S24, S29, S11): không có trong bộ chọn khi ghi; Giao dịch cũ giữ nguyên; cuối S24/S29 có nhóm thu gọn "Đã ẩn (N)" / "Đã lưu trữ (N)" để bỏ ẩn / bỏ lưu trữ (Chủ hộ với Tài khoản tiền và Quỹ chung; chủ Quỹ với Quỹ riêng); Quỹ riêng lưu trữ ẩn danh (người đã rời Hộ) không ai bỏ lưu trữ được. (EXPERIENCE §State Patterns; FR-7, FR-13, FR-6)
UX-DR278: **Tài khoản tiền đã xoá** (S28): khôi phục được; Chuyển khoản với phía còn dùng vẫn hiện. (EXPERIENCE §State Patterns; FR-7)
UX-DR279: **Quyền thông báo bị từ chối** (S34 › Nhắc ghi sổ): công tắc không bật được + dòng giải thích cách cho phép trong hệ thống/trình duyệt; iPhone chưa thêm vào màn hình chính: giải thích phải thêm trước. (EXPERIENCE §State Patterns; FR-56)
UX-DR280: **Đăng xuất khi còn thay đổi chưa đồng bộ** (S36): hộp thoại nêu số Giao dịch chưa đồng bộ; "Đồng bộ rồi đăng xuất" / "Huỷ"; offline: lựa chọn đầu chờ tới khi có mạng `[ASSUMPTION]`. (EXPERIENCE §State Patterns; FR-1)
UX-DR281: **Giao dịch trong Thùng rác** (S33): "Còn N ngày để khôi phục". (EXPERIENCE §State Patterns; FR-14)

##### 9. Voice & Tone (quy tắc chuỗi có thể kiểm)

UX-DR282: Câu ngắn nói việc đã xảy ra và hậu quả ("Đã lưu trên máy này. Sẽ đồng bộ khi có mạng."); cấm "Lỗi mạng", "Thao tác thất bại" không nói hậu quả. (EXPERIENCE §Voice and Tone)
UX-DR283: Con số nói gồm và không gồm gì ("Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi"; "Không gồm Quỹ riêng của người khác"); cấm khẳng định chung chung ("Mọi giao dịch đã cập nhật", "Sổ đã xác minh", "Đã mã hoá"). (EXPERIENCE §Voice and Tone)
UX-DR284: Hộp thoại xác nhận nêu **số lượng** và **hậu quả** ("Đổi 12 Giao dịch, bỏ qua 2 Chuyển khoản."; "Xoá Techcombank: 148 Giao dịch bị ảnh hưởng."); cấm "Bạn có chắc không?" trống rỗng. (EXPERIENCE §Voice and Tone; FR-52, FR-7)
UX-DR285: Câu lỗi nói cách sửa ("Chưa xong — bỏ dấu + ở cuối hoặc gõ tiếp"); cấm "Biểu thức không hợp lệ". Giọng trung tính, không cảm thán, không khen thưởng. (EXPERIENCE §Voice and Tone)
UX-DR286: Nhắc ghi sổ không chứa số tiền, tên Tài khoản tiền hay tên Quỹ; không lộ số tiền trên màn hình khoá. (EXPERIENCE §Voice and Tone; FR-56)
UX-DR287: Từ vựng: nhãn tiếng Việt = thuật ngữ PRD §3, viết hoa như PRD, kèm bản tiếng Anh: Hộ/Household; Chủ hộ·Người ghi·Người xem / Owner·Recorder·Viewer ("Recorder" chỉ là nhãn hiển thị, mã vai trò trong code/API là `editor`, không đặt tên thứ ba); Thành viên/Member, Lời mời/Invite; Tài khoản tiền/Money account; Quỹ, Quỹ chung, Quỹ riêng, "Quỹ riêng của Lan", Quỹ nhận mặc định / Fund, Shared fund, Private fund, Lan's private fund, Default receiving fund; Tài khoản thanh toán/Payment account; Danh mục hai cấp "Ăn uống › Đi chợ"; Giao dịch, Thu, Chi, Hoàn / Transaction, Income, Expense, Refund; Chuyển khoản nội bộ, Phí / Internal transfer, Fee; Mẫu giao dịch/Template; Kỳ/Period; chờ đồng bộ/Pending sync. (EXPERIENCE §Voice and Tone › Từ vựng)
UX-DR288: Nhãn tiếng Anh còn tạm `[ASSUMPTION]`: Report · Trend · Budget (tab Báo cáo), Remaining (Còn lại), Adjustment (Giao dịch điều chỉnh); các thuật ngữ khác (Số dư, Dư nợ, Số phải trả, Trả góp, Ghi chú theo ngày, Ngân sách, Lịch sử sửa, Tiền chính, Tiền tệ phụ, Tính vào tổng, Chuyển khoản tính như Chi) dịch sát nghĩa khi làm bản tiếng Anh. (EXPERIENCE §Voice and Tone › Từ vựng; UX-Q5)
UX-DR289: Định dạng VND: vi `392.000 ₫`, en `₫392,000`; Chi `−392.000 ₫` chữ màu Chi; Thu `+5.000.000 ₫` chữ màu Thu (en `−₫392,000`, `+₫5,000,000`). (EXPERIENCE §Voice and Tone › Định dạng số tiền và ngày; FR-45, FR-11)
UX-DR290: Hoàn tiền (Chi âm) hiển thị `+25.000 ₫` màu Thu + tag "Hoàn" (en "Refund"), nằm dưới Danh mục Chi gốc; Thu âm `−X ₫` màu Chi + tag "Giảm thu" (en "Income reversal") `[ASSUMPTION]`. (EXPERIENCE §Voice and Tone › Định dạng)
UX-DR291: Chuyển khoản nội bộ: không dấu, màu transfer, "Techcombank → MoMo"; phí "Phí −3.300 ₫". (EXPERIENCE §Voice and Tone › Định dạng)
UX-DR292: Mọi tổng, Còn lại và Số dư âm (tài khoản, tổng nhóm, mọi tổng) luôn có dấu `−` và chữ màu Chi: `−1.200.000 ₫` (Vương chốt 25/11/2026); tổng Thu có `+`, tổng Chi có `−`. (EXPERIENCE §Voice and Tone › Định dạng)
UX-DR293: Tiền tệ có thập phân: vi `1.500,50 US$`, en `US$1,500.50`. Ngày: vi `24/11/2026`, en `Nov 24, 2026`. Kỳ: vi `05/11 – 04/12/2026` `[ASSUMPTION]`, en `Nov 5 – Dec 4, 2026`. (EXPERIENCE §Voice and Tone › Định dạng)
UX-DR294: Dấu trừ là U+2212 (`−`); số tiền lớn **không** viết tắt (`20k`, `1,2tr`) ở bất kỳ màn nào `[ASSUMPTION]`. (EXPERIENCE §Voice and Tone › Định dạng)

##### 10. Accessibility Floor

UX-DR295: Mục tiêu WCAG 2.2 AA và chuẩn Android / Material; NFR-11 bắt buộc cho luồng ghi (S11) và báo cáo (S16–S18). (EXPERIENCE §Accessibility Floor)
UX-DR296: Cỡ chữ hệ thống tới **200%**: thanh và hàng giãn theo chữ (`minHeight`), nhãn xuống dòng, số tiền không bị cắt hay thu nhỏ khó đọc. (EXPERIENCE §Accessibility Floor › Cỡ chữ và bố cục)
UX-DR297: S11 ở 200%: toàn bộ vùng trên thanh Lưu cuộn được (gồm bàn phím số); phím số giãn chiều cao, chữ trên phím co tối đa 1.5× nhưng nhãn đọc giữ nguyên, không chữ số nào bị cắt; nút "Ẩn bàn phím số" để lộ các trường; thanh Lưu luôn trong màn — từ 175% nhãn bỏ số tiền ("Lưu") nhưng semantics vẫn đọc số tiền; biểu thức dài xuống dòng, dòng kết quả không bao giờ bị cắt. Cần một mock S11 ở 200% trước khi làm. (EXPERIENCE §Accessibility Floor › S11 ở 200%)
UX-DR298: Lịch ở cỡ chữ lớn: > 130% mỗi ô chỉ hiện Chi (có dấu) + biểu tượng ghi chú; ≥ 175% cách xem Lịch hiện thành danh sách ngày theo tuần (mỗi ngày một hàng Thu / Chi / Còn lại) `[ASSUMPTION ngưỡng]`; Tuần / Tháng: ba cột xếp dọc. (EXPERIENCE §Accessibility Floor › Lịch ở cỡ chữ lớn)
UX-DR299: Bottom-nav: nhãn co tối đa 1.3×, không thay bằng chỉ biểu tượng; chip Vai trò xuống dòng; pill xuống dòng riêng dưới tiêu đề hàng; chữ dài hơn ~40% (en/vi) không vỡ bố cục (xuống dòng hoặc cuộn, không cắt). (EXPERIENCE §Accessibility Floor › Cỡ chữ và bố cục)
UX-DR300: Bản web reflow tới 320 CSS px không cuộn ngang (trừ bảng S14: có cuộn ngang và cột số tiền dính). (EXPERIENCE §Accessibility Floor › Cỡ chữ và bố cục)
UX-DR301: Cài đặt "Cỡ chữ" trong app (Cài đặt › Hiển thị, 100–200%, mọi nền tảng; app native mặc định theo cỡ chữ hệ thống) để đạt NFR-11 trên iPhone web (Vương chốt 25/11/2026, đã vào PRD NFR-11). Trên web, phóng to dựa vào zoom trình duyệt tới 200% vì Safari không truyền Dynamic Type. (EXPERIENCE §Responsive & Platform › Khả năng tiếp cận trên bản web)
UX-DR302: Cây semantics của Flutter web **bật ngay khi khởi động**, không cần người dùng trình đọc màn hình tìm nút "Enable accessibility" `[ASSUMPTION — UX-Q19(a), chặn kiến trúc]`. Giới hạn đã biết: chế độ màu cưỡng bức / tương phản cao của OS trên desktop không áp được cho nội dung canvas. (EXPERIENCE §Responsive & Platform)
UX-DR303: Mọi số tiền có nhãn đọc dựng **từ giá trị**, không từ ký tự hiển thị; nhãn đọc theo Ngôn ngữ giao diện và gắn mã ngôn ngữ đó. (EXPERIENCE §Accessibility Floor › Đọc số tiền)
UX-DR304: Bảng nhãn đọc số tiền (vi/en) phải được triển khai đúng: Chi "Chi 392.000 đồng"; Thu "Thu 5.000.000 đồng"; Hoàn "Hoàn tiền, <Danh mục>, 25.000 đồng" (không bao giờ "Thu"); Thu âm "Giảm thu, <Danh mục>, X đồng" `[ASSUMPTION]`; Chuyển khoản "Chuyển khoản 2.000.000 đồng, Techcombank sang MoMo, phí 3.300 đồng"; Tính như Chi "… tính như Chi"; ngoại tệ "Chi 50 đô la Mỹ, khoảng 1.270.000 đồng"; tổng "Thu kỳ này …"/"Chi kỳ này …"; Còn lại "Còn lại …"/"Còn lại âm …" + chú thích phạm vi; Số dư "Số dư <TK> …"/"… âm …"; Dư nợ, Số phải trả kèm hạn; Ngân sách "<DM>: đã chi X trên Y đồng, còn Z"/"… vượt Z đồng"; ô bảng S14 "Số tiền, Chi 392.000 đồng"; dòng kết quả "bằng 392.000 đồng"; ô số tiền "Số tiền, Chi, 350000 cộng 42000, bằng 392.000 đồng"; nút Lưu "Lưu Chi 392.000 đồng". (EXPERIENCE §Accessibility Floor › Đọc số tiền)
UX-DR305: Mỗi phím `keypad-key` có nhãn đọc ("cộng", "trừ", "nhân", "chia", "ba số không", "xoá"). (EXPERIENCE §Accessibility Floor › Trình đọc màn hình)
UX-DR306: `transaction-row` đọc thành một câu: loại và số tiền, Danh mục hoặc "Techcombank sang MoMo", Tài khoản tiền, Người tạo, ngày, rồi nhãn phụ ("hoàn tiền", "điều chỉnh", "sắp tới", "có 2 ảnh", "chờ đồng bộ", lý do bị từ chối). (EXPERIENCE §Accessibility Floor › Trình đọc màn hình)
UX-DR307: Lịch: mỗi ô ngày là một mục ("Thứ Ba, 24 tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng, có 1 ghi chú"); ngày trống vẫn nhận tiêu điểm ("… không có Giao dịch"); hôm nay thêm "hôm nay"; di chuyển trái → phải, trên → dưới; chạm đúp → "Mở ngày …". Tuần / Tháng: "Tuần 16 đến 22 tháng 11: Thu …, Chi …, Còn lại …". (EXPERIENCE §Accessibility Floor › Trình đọc màn hình)
UX-DR308: Quỹ riêng đọc: người khác "Quỹ riêng của Lan, ẩn tên Quỹ và số dư"; bộ chọn Đích "… tiền vào Quỹ nhận mặc định của Lan"; chủ Quỹ "<tên Quỹ>, Quỹ riêng, chỉ bạn thấy"; biểu tượng khoá là trang trí. (EXPERIENCE §Accessibility Floor › Trình đọc màn hình)
UX-DR309: Biểu đồ: đọc dòng tóm tắt; "Xem dạng bảng" mở bảng đọc được; breakdown hai cấp báo "đã mở"/"đã gập". (EXPERIENCE §Accessibility Floor › Trình đọc màn hình)
UX-DR310: Thông báo trạng thái lịch sự, không cướp tiêu điểm: sau Lưu ("Đã lưu Chi 392.000 đồng trên máy này, chờ đồng bộ" / online "Đã lưu Chi 392.000 đồng"); mất/có mạng (một lần); "N Giao dịch khớp" sau khi lọc ổn định; "Đã chọn N"; tiến độ nhập theo mốc; lỗi biểu thức sau khi ngừng gõ; thay đổi bị từ chối / không được giữ (một lần); "N Giao dịch chờ đồng bộ" chỉ đọc khi N đổi sau một lần lưu hoặc về 0. (EXPERIENCE §Accessibility Floor › Trình đọc màn hình)
UX-DR311: Heading và landmark: Home "Kỳ này", "Ghi nhanh", "Mẫu giao dịch", "Số dư", "Giao dịch gần đây"; Báo cáo › tab Báo cáo "Tóm tắt", "Biểu đồ", "Chi tiết theo <tab>"; tab Xu hướng: tiêu đề biểu đồ; tab Ngân sách "Ngân sách so với thực chi"; Sổ: mỗi tiêu đề nhóm ngày; S24: mỗi tiêu đề nhóm; desktop landmark điều hướng / nội dung / ngăn bên. (EXPERIENCE §Accessibility Floor › Trình đọc màn hình) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.13–4.16: Home "Kỳ này" (dòng đầu Period card), "Ghi nhanh", "Mẫu giao dịch", "Giao dịch gần đây", "Số dư"; "Tóm tắt" của Báo cáo chỉ trong semantics của `summary-strip` (UX-DR428, UX-DR434, UX-DR436).
UX-DR312: Ở bản tiếng Anh, chuỗi tiếng Việt hiện thay chỗ chưa dịch mang mã `vi` trong semantics; dữ liệu người dùng đọc bằng giọng của Ngôn ngữ giao diện (giới hạn chấp nhận). (EXPERIENCE §Accessibility Floor › Ngôn ngữ của từng phần)
UX-DR313: Điều khiển bị tắt (Lưu, ⇄, ô chọn, Nhập offline, công tắc nhắc trên iPhone web) vẫn nhận tiêu điểm và đọc lý do làm gợi ý; mọi trường có nhãn hiện cố định, nhãn đọc trùng chữ hiện. (EXPERIENCE §Accessibility Floor › Trình đọc màn hình)
UX-DR314: Thứ tự tiêu điểm theo thứ tự đọc; S11: loại → số tiền → Danh mục → Tài khoản tiền → ngày → ghi chú → Tag/Ảnh → trường điều kiện → Lưu. Focus-ring hiện trên mọi phần tử khi dùng bàn phím (desktop, bàn phím rời, switch access). (EXPERIENCE §Accessibility Floor › Tiêu điểm)
UX-DR315: Sau Lưu S11: form đóng, tiêu điểm về đúng nút đã mở ([+], nút ghi nhanh, chip Mẫu, "+ Ghi giao dịch" trên sidebar, "Giao dịch mới" / "Chuyển khoản" ở đầu trang Book, tiêu đề ngày); Book desktop: tiêu điểm vào hàng vừa thêm (kể cả khi mở từ sidebar); đóng không lưu → về nút đã mở; kèm thông báo trạng thái. (EXPERIENCE §Accessibility Floor › Tiêu điểm)
UX-DR316: Hộp thoại, sheet, ngăn bên giữ tiêu điểm bên trong khi mở; đóng → trả về phần tử đã mở. Xoá từ S12: S12 đóng, tiêu điểm tới hàng kế tiếp (hoặc hàng trước nếu là hàng cuối) + snackbar. Không phần tử nhận tiêu điểm nào bị thanh dính che (cuộn đệm bằng chiều cao vùng dính). (EXPERIENCE §Accessibility Floor › Tiêu điểm)
UX-DR317: Vùng chạm ≥ 48dp trên Android và web điện thoại cho mọi phần tử tương tác (phím số, chip, nút ✕ của chip có vùng riêng, nút ‹ ›, ô chọn); desktop với con trỏ ≥ 24×24 px. (EXPERIENCE §Accessibility Floor › Vùng chạm và thao tác)
UX-DR318: Mọi cử chỉ có cách khác một chạm: nhấn giữ (Chọn nhiều), kéo sắp xếp (Lên/Xuống), vuốt ảnh (Trước/Sau + "Ảnh 2 trên 5"), vuốt đóng sheet (nút Đóng). Hỗ trợ cả dọc và ngang. (EXPERIENCE §Accessibility Floor › Vùng chạm và thao tác)
UX-DR319: Không chỉ dùng màu: mọi số tiền và mọi tổng có dấu `+`/`−` hoặc nhãn (hàng, tổng ngày, ô lịch — Thu dòng trên, Chi dòng dưới, đều có dấu; Tuần/Tháng có nhãn cột; Còn lại âm, Số dư âm); Chuyển khoản có "→" và tag; hoàn tiền có tag "Hoàn"; chờ đồng bộ có chữ; Quỹ riêng có khoá + chữ; trạng thái chọn có chỉ báo hình dạng; công tắc có vị trí núm + dấu check. (EXPERIENCE §Accessibility Floor › Không chỉ dùng màu)
UX-DR320: Màu Thu/Chi tự chọn (S34): chọn từ bộ cặp màu định sẵn, mỗi cặp đạt 4.5:1 (chữ) và 3:1 (biểu tượng) ở cả sáng lẫn tối; không cho Thu và Chi trùng cặp; xem trước với `+5.000.000 ₫` / `−392.000 ₫` ở cả hai chế độ; có "Khôi phục mặc định"; không có bộ chọn màu tự do `[ASSUMPTION]`. (EXPERIENCE §Accessibility Floor; FR-25)
UX-DR321: Khoá app: thời gian hỏi lại có lựa chọn dài và "Chỉ khi rời app" `[ASSUMPTION danh sách]`; khoá không làm mất việc đang nhập. `pin-pad`: phím có nhãn chữ số; đã nhập đọc "đã nhập 3 trên 6" (không đọc chữ số); sai PIN: "PIN không đúng" + thông báo; "Quên PIN?" → đăng nhập lại (WCAG 3.3.8); trên web ô PIN nhận dán và trình quản lý mật khẩu `[ASSUMPTION]`. (EXPERIENCE §Accessibility Floor › Khoá app và PIN; FR-2)
UX-DR322: Tôn trọng giảm chuyển động: biểu tượng đồng bộ không quay (luôn tĩnh); skeleton tĩnh (bình thường dừng sau 5 giây); sheet, ngăn bên, chuyển màn dùng mờ dần thay trượt; tắt hiệu ứng thu nhỏ khi nhấn. Không có hoạt ảnh bắt buộc để hiểu trạng thái. (EXPERIENCE §Accessibility Floor › Chuyển động và rung)
UX-DR323: Rung (phím số, Lưu) chỉ bổ sung, theo cài đặt phản hồi chạm của hệ thống, không bao giờ là xác nhận duy nhất. Khi hệ thống bật giảm độ trong suốt / tương phản cao: thanh trên và thanh dưới thành nền đặc. (EXPERIENCE §Accessibility Floor › Chuyển động và rung)

##### 11. Quyền riêng tư Quỹ riêng trên mọi bề mặt

UX-DR324: Mô hình hiện hành (FR-13) thay mọi quyết định cũ về che tên Quỹ trên dòng Thu/Chi: chủ Quỹ thấy Quỹ riêng như mọi Tài khoản tiền (Số dư vào tổng nhóm, tổng Số dư, tài sản ròng của chính người đó; Thu/Chi bên trong vào Period card, tổng Sổ, Báo cáo, Ngân sách của chính người đó); chỉ Quỹ riêng của **người khác** bị loại, "người khác" gồm **cả Chủ hộ**; chú thích "Không gồm Quỹ riêng của người khác" luôn hiện. (EXPERIENCE §Quyền riêng tư Quỹ riêng)
UX-DR325: Nhãn: ở mọi chỗ người khác thấy (bộ chọn Đích, dòng Sổ, S12, bảng S14, file xuất) phía Quỹ riêng ghi **"Quỹ riêng của <tên Thành viên chủ Quỹ>"** kèm khoá — không bao giờ có tên Quỹ; mọi Quỹ riêng của cùng một người hiện cùng một nhãn (không lộ số lượng); Thành viên đã xoá tài khoản → "Quỹ riêng của Thành viên cũ". (EXPERIENCE §Quyền riêng tư › Nhãn)
UX-DR326: Quỹ nhận mặc định: mỗi Thành viên có Quỹ riêng chọn một Quỹ làm mặc định bằng công tắc ở S25 (bật ở Quỹ này tắt ở Quỹ kia); Quỹ riêng đầu tiên tự là mặc định. (EXPERIENCE §Quyền riêng tư › Quỹ nhận mặc định; FR-13)
UX-DR327: Người khác thấy **một** đích mỗi Thành viên; tiền chuyển tới vào Quỹ nhận mặc định **tại lúc lưu**; đổi mặc định sau đó không chuyển khoản cũ; chủ Quỹ thấy khoản nhận với tên Quỹ thật của mình. (EXPERIENCE §Quyền riêng tư › Quỹ nhận mặc định)
UX-DR328: Lưu trữ hoặc xoá Quỹ đang là mặc định: còn Quỹ riêng khác → buộc chủ Quỹ chọn mặc định mới trước khi xác nhận; không còn → Thành viên đó biến khỏi bộ chọn Đích của người khác `[ASSUMPTION — UX-Q23]`. (EXPERIENCE §Quyền riêng tư › Quỹ nhận mặc định)
UX-DR329: Sổ (mọi cách xem), S14, Home › Giao dịch gần đây: người khác chỉ thấy Chuyển khoản vào/ra ("Techcombank → Quỹ riêng của Lan" + private-fund-badge); không bao giờ thấy Thu/Chi trong Quỹ riêng (không có dòng, không có nhãn che). (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR330: Tổng Sổ, Period card, Báo cáo, Ngân sách, Carry-over, widget tổng: không gồm Thu/Chi trong Quỹ riêng của người khác; chú thích luôn hiện; không có dòng gộp "Quỹ riêng" trong breakdown Danh mục hay Quỹ. (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR331: Tài khoản tiền, Quỹ, Home › Số dư, tài sản ròng: không có dòng Quỹ riêng của người khác; tổng không gồm Số dư của nó; không lộ tên Quỹ, Số dư, số lượng Quỹ. Chi tiết Tài khoản tiền phía bên kia: Chuyển khoản vào/ra Quỹ riêng vẫn tính vào Số dư phía này. (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR332: Bộ chọn Tài khoản tiền (S11): "Quỹ riêng của Lan" (khoá, dòng phụ "Ẩn tên Quỹ và Số dư") chỉ có ở **Đích** của Chuyển khoản; không có ở Nguồn hay ở Thu/Chi. (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR333: Tìm kiếm, lọc: không lọc được theo Quỹ riêng của người khác; kết quả không gồm Thu/Chi bên trong. (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR334: S12 chi tiết và Lịch sử sửa: phía Quỹ là "Quỹ riêng của Lan" ở mọi phiên bản; người khác không thấy Lịch sử sửa của Thu/Chi bên trong. (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR335: S12 hành động trên Chuyển khoản chạm Quỹ riêng của người khác: **Người tạo** của Chuyển khoản **vào** có Sửa và Xoá (Đích khoá ở "Quỹ riêng của Lan", ⇄ tắt); **mọi người khác kể cả Chủ hộ** (vào hay ra) chỉ xem — không Sửa / Xoá / Sao chép / chọn nhiều, có dòng lý do "Giao dịch có Quỹ riêng của Lan — chỉ Lan hoặc người tạo sửa được"; **chủ Quỹ** đủ hành động trên mọi Giao dịch của Quỹ, kể cả khoản người khác chuyển vào. (EXPERIENCE §Quyền riêng tư › S12 hành động)
UX-DR336: Sao chép: bản sao để trống phía Quỹ riêng (FR-51); sửa hàng loạt: ô chọn tắt với Chuyển khoản đó (FR-52). (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR337: Mẫu (S31), Giao dịch định kỳ (S32), gợi ý ghi chú: người khác không chọn được "Quỹ riêng của <tên>" làm Đích `[ASSUMPTION — UX-Q21]`; không thấy Mẫu / Giao dịch định kỳ của chủ Quỹ dùng Quỹ riêng, gợi ý ghi chú không lấy từ đó. (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR338: Xuất (Excel/CSV/JSON): Chuyển khoản ghi "Quỹ riêng của Lan"; không xuất gì khác của Quỹ riêng người khác. Nhập Excel: cột Tài khoản tiền chỉ nhận Tài khoản tiền người nhập được xem. (EXPERIENCE §Quyền riêng tư › bảng; FR-57)
UX-DR339: Nhắc, thông báo, widget không bao giờ hiện tên Quỹ hay số tiền. (EXPERIENCE §Quyền riêng tư › bảng)
UX-DR340: Quỹ riêng lưu trữ ẩn danh (chủ đã rời Hộ / xoá tài khoản): xử lý như mọi Quỹ riêng của người khác, không còn trong bộ chọn Đích; không ai (kể cả Chủ hộ) xem được. (EXPERIENCE §Quyền riêng tư › bảng; FR-6)

##### 12. Đăng nhập và tài khoản

UX-DR341: S1 có ba lựa chọn: "Tiếp tục với Google" · "Đăng nhập bằng email" · "Tạo tài khoản bằng email". Phần riêng OurMoney, không theo MM. (EXPERIENCE §Đăng nhập và tài khoản; FR-1)
UX-DR342: Đăng nhập email: email + mật khẩu (nút hiện/ẩn) + "Quên mật khẩu?"; cho phép tự điền và dán; sai → "Email hoặc mật khẩu không đúng" (không nói phần nào sai); thử quá nhiều lần → "Thử lại sau ít phút" `[ASSUMPTION]`. (EXPERIENCE §Đăng nhập và tài khoản)
UX-DR343: Tạo tài khoản email: yêu cầu mật khẩu hiện trước khi gõ `[ASSUMPTION: tối thiểu 8 ký tự]`; email đã có → "Email này đã có tài khoản" + "Đăng nhập" / "Quên mật khẩu"; xác minh email: gửi nhưng không chặn dùng app `[ASSUMPTION — UX-Q22]`. (EXPERIENCE §Đăng nhập và tài khoản)
UX-DR344: Quên mật khẩu: nhập email → "Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại" (không lộ email tồn tại) → link mở trang đặt lại → quay về S1. (EXPERIENCE §Đăng nhập và tài khoản)
UX-DR345: Định tuyến sau đăng nhập: lần đầu → S2; đến từ link mời → tiếp S4; đến từ S8 → luồng xoá tài khoản; đã có Hộ → Home của Hộ gần nhất; chưa có Hộ → S3 (kèm "Tôi có mã mời"). (EXPERIENCE §Đăng nhập và tài khoản)
UX-DR346: Cài PIN (S34 › Bảo mật): bật khoá → nhập PIN → nhập lại → chọn thời gian hỏi lại → bật sinh trắc nếu thiết bị có (Android: vân tay; web: WebAuthn khi trình duyệt hỗ trợ); độ dài PIN `[ASSUMPTION: 4–6 chữ số]`. S6 mở khoá: pin-pad; sinh trắc tự hỏi khi bật; "Quên PIN?" → đăng nhập lại. (EXPERIENCE §Đăng nhập và tài khoản; FR-2)
UX-DR347: S8 trang xoá công khai: đăng nhập (Google/email) → luồng hai bước như S37; lỗi: sai đăng nhập, mất mạng ("Cần mạng" + Thử lại), tài khoản đã xoá ("Tài khoản này đã được xoá"), đang chờ xoá ("Yêu cầu xoá đã ghi nhận ngày …, hoàn tất trong thời hạn ở chính sách bảo mật"); một trang, không dùng khung điều hướng app. (EXPERIENCE §Đăng nhập và tài khoản; FR-31, CR-10)

##### 13. Hành vi theo Money Manager (HV-1…HV-21)

UX-DR348: **HV-1 Trả góp — ghi và sau khi lưu** (FR-53, FR-9): S11 tab Chi với Tài khoản tiền là thẻ tín dụng → trường thu gọn "Trả góp", nhập n tháng, hiện trước số tiền mỗi phần; tài khoản khác thẻ không có trường. Sau lưu: một Giao dịch Chi đủ số tiền vào ngày mua; S12 có khối Trả góp (đã trả x/n, còn lại, tổng); S27 có "Trả góp đang chạy". (EXPERIENCE HV-1)
UX-DR349: **HV-1 Gắn Trả góp cho khoản Chi đã có** (FR-53, FR-30): điểm vào S12 của khoản Chi trên thẻ → "Trả góp" (Chủ hộ, Người ghi), hoặc từ danh sách khai lại (HV-20) → S27 › "Gắn Trả góp" → chọn khoản Chi của thẻ; nhập n; app tính sẵn "đã trả x/n" từ ngày mua và các Chu kỳ sao kê đã chốt kèm giải thích; không cho sửa x bằng tay `[ASSUMPTION — UX-Q20]`. (EXPERIENCE HV-1)
UX-DR350: **HV-1 Sửa / dừng / sao chép Trả góp** (FR-53, FR-51; vị trí M): cùng một hành động ở S27 và S12: sửa n hoặc "Tất toán sớm", hộp thoại nói phần chưa đến hạn xử lý thế nào; Sao chép không chép liên kết Trả góp; đổi Tài khoản tiền khỏi thẻ: chưa quyết (UX-Q9). (EXPERIENCE HV-1)
UX-DR351: **HV-2 Nhập Excel** (FR-57, FR-30; vị trí F): Cài đặt › Nhập (Chủ hộ; người khác không thấy mục `[ASSUMPTION]`) → nguồn "Money Manager" hoặc "Excel theo mẫu"; "Tải file mẫu" → `.xlsx` tên cột theo Ngôn ngữ giao diện; xem trước/nhập như UJ-1 bước 5–6, báo dòng trùng sẽ bỏ qua; cần mạng (offline: nút tắt kèm lý do). (EXPERIENCE HV-2)
UX-DR352: **HV-2 Xuất** (FR-31, CR-3): S19 bottom-sheet "Xuất": Định dạng Excel (.xlsx) / CSV (JSON chỉ ở Cài đặt); Khoảng: Kỳ đang xem (mặc định, ghi khoảng) / Toàn bộ dữ liệu / Tuỳ chọn; một nút chính nói việc "Xuất CSV · 05/11 – 04/12/2026" → lưu về máy / bảng chia sẻ; mọi Vai trò, theo quyền xem (FR-13); xuất từ Sổ đang lọc: UX-Q8. (EXPERIENCE HV-2)
UX-DR353: **HV-3 Chuyển khoản tính như Chi** (FR-50, FR-10): S25 của tài khoản tiết kiệm, bảo hiểm, đầu tư, khoản vay có công tắc (mặc định tắt; Chủ hộ); bật/tắt → hộp thoại "áp cho cả Chuyển khoản cũ, báo cáo sẽ tính lại"; trong sổ vẫn là dòng Chuyển khoản (không Danh mục, trung tính) + tag "Tính như Chi", tính vào tổng Chi; Báo cáo tab Danh mục có dòng riêng mang tên Tài khoản tiền đích, tab Tài khoản tiền/Quỹ thuộc tài khoản nguồn; Ngân sách theo FR-26. (EXPERIENCE HV-3)
UX-DR354: **HV-4 Đa tiền tệ** (FR-11; vị trí A): S23 › Tiền tệ phụ (Chủ hộ): thêm tiền tệ, tỷ giá hiện hành, "Cập nhật mọi tỷ giá"; Tiền chính chỉ đọc khi Hộ đã có Giao dịch. Thu/Chi: số tiền theo tiền tệ của Tài khoản tiền, trường "Tỷ giá" thu gọn điền sẵn, sửa được, dòng phụ "≈ X ₫" `[ASSUMPTION]`. Chuyển khoản khác tiền tệ: ba ô (nguồn, tỷ giá, đích), ô vừa tính lại nháy nhãn "đã tính lại" (không chỉ màu); phí theo tiền tệ nguồn. Dòng hiện tiền tệ gốc; mọi tổng bằng Tiền chính. (EXPERIENCE HV-4)
UX-DR355: **HV-5 Số tiền âm / hoàn tiền** (FR-14): gõ `−` ở đầu ô số tiền tab Chi/Thu, chọn cùng Danh mục với khoản gốc, dòng kết quả "= −25.000 ₫"; Chi âm hiển thị `+25.000 ₫` màu Thu + tag "Hoàn", nằm dưới Danh mục Chi, trừ thẳng vào tổng Chi, báo cáo, Ngân sách; đọc "Hoàn tiền, <Danh mục>, 25.000 đồng"; Thu âm `−X ₫` màu Chi + "Giảm thu" `[ASSUMPTION — UX-Q24]`. (EXPERIENCE HV-5)
UX-DR356: **HV-6 Sao chép** (FR-51): S12 › menu › "Sao chép" → "Giữ ngày gốc" / "Lấy hôm nay" → S11 mở với mọi trường đã chép (trừ những gì FR-51 loại), chưa lưu tới khi bấm Lưu; Người xem không có. (EXPERIENCE HV-6)
UX-DR357: **HV-7 Sửa hàng loạt** (FR-52): chọn theo §Chọn nhiều; một trường mỗi lần (ngày, ghi chú, Tài khoản tiền, Danh mục, Tag) hoặc Xoá; bộ chọn chỉ có giá trị hợp lệ (Danh mục theo loại; Tài khoản tiền người sửa được xem); xác nhận "Đổi N Giao dịch, bỏ qua M (lý do)", Xoá "Chuyển N Giao dịch vào Thùng rác (khôi phục trong 30 ngày)"; sau: mỗi Giao dịch một mục Lịch sử sửa, thoát chế độ chọn, snackbar + thông báo "Đã đổi N Giao dịch", offline có pill. (EXPERIENCE HV-7)
UX-DR358: **HV-8 Cách xem Ngày / Lịch** (FR-25, FR-55): Ngày — nhóm theo ngày, Thu/Chi mỗi ngày, Ghi chú theo ngày đầu nhóm, dòng Carry-over đầu Kỳ khi bật. Lịch — lịch tháng của Kỳ: Thu, Chi từng ngày (Còn lại của ngày ở cách xem Ngày và trong nhãn đọc), biểu tượng ghi chú; Còn lại của Kỳ (gồm Carry-over khi bật) ở thẻ tổng trên lịch; chạm ngày → Ngày. (EXPERIENCE HV-8)
UX-DR359: **HV-8 Cách xem Tuần / Tháng / Tổng kết / Notes / màn mở đầu** (FR-25, FR-55; vị trí E, I): Tuần — mỗi tuần trong Kỳ một period-row Thu/Chi/Còn lại, tuần đầu/cuối có thể ngắn hơn, không Carry-over. Tháng — mỗi Kỳ trong năm một dòng, bộ chọn khoảng đổi theo năm `[ASSUMPTION]`, không Carry-over. Tổng kết — Thu, Chi, Còn lại của Kỳ (gồm Carry-over khi bật), chi theo Tài khoản tiền, Ngân sách rút gọn (budget-bar). Notes — mọi Ghi chú theo ngày, mới nhất trước `[ASSUMPTION]`, chạm → S15. Màn mở đầu của Sổ: Cài đặt › Hiển thị, Ngày hoặc Lịch, theo Người dùng. (EXPERIENCE HV-8)
UX-DR360: **HV-8 Xu hướng** (FR-24): tab Xu hướng — mỗi Kỳ một nhóm cột Thu/Chi + đường Còn lại; dòng tóm tắt ("Chi cao nhất: 05/08 – 04/09, 27.900.000 ₫") + "Xem dạng bảng"; cửa sổ 6 Kỳ kết thúc ở Kỳ đang chọn, period-selector lùi/tiến một Kỳ `[ASSUMPTION]`; xu hướng một Danh mục từ "Xem xu hướng" trong hàng Danh mục đã mở ở tab Báo cáo → tab Xu hướng lọc theo Danh mục đó, có chip ✕ bỏ lọc. (EXPERIENCE HV-8)
UX-DR361: **HV-9 Carry-over** (FR-54; vị trí A): S23 công tắc "Chuyển số dư sang Kỳ sau" (Chủ hộ, mặc định tắt); bật/tắt → hộp thoại nói các cách xem sổ sẽ tính lại; khi bật **chỉ** vào Sổ › Ngày (carry-over-row đầu Kỳ), Lịch, Tổng kết; **không** vào Báo cáo, Ngân sách, Sổ › Tuần/Tháng, "Tổng của kết quả", thẻ theo Tài khoản tiền S14, màn Tài khoản tiền (luôn Số dư luỹ kế); Period card Home và widget tổng không gồm `[ASSUMPTION — UX-Q18]`. (EXPERIENCE HV-9)
UX-DR362: **HV-10 Ghi chú theo ngày** (FR-55): Chủ hộ, Người ghi; tạo từ ô ngày (Lịch, qua menu của ô) hoặc nút "Tạo" ở Notes `[Vuong xác nhận 08/12: điểm vào]`, sửa bằng cách chạm `day-note-card`; không tạo từ tiêu đề ngày (từ Story 4.12 chạm tiêu đề ngày là ghi Giao dịch, UX-DR426) `[Vuong xác nhận 08/12]`; S15: ngày, nội dung, màu tuỳ chọn (sáu màu `accentPalette` thành hàng ô tròn, mỗi ô có nhãn đọc tên màu, kèm "Không màu" `[Vuong xác nhận 08/12]`); một ngày nhiều ghi chú; ghi offline được, có pill `[Vuong xác nhận 08/12: pill]`; cả Hộ thấy; tìm kiếm Sổ tìm cả ghi chú này. (EXPERIENCE HV-10)
UX-DR363: **HV-11 Ngân sách — xem** (FR-26; vị trí D): tab Ngân sách theo period-selector; thứ tự: dòng tóm tắt bằng chữ ("1 Danh mục vượt Ngân sách: Ăn uống, vượt 600.000 ₫") → hàng tổng Ngân sách (tổng đã chi / tổng hạn mức) → mỗi Danh mục có Ngân sách một budget-bar ("đã chi / hạn mức" + "Còn X"/"Vượt X") → Danh mục chưa có Ngân sách ghi "Chưa đặt", không thanh → chú thích "Không gồm Quỹ riêng của người khác" → "Xem dạng bảng"; mọi Thành viên xem theo quyền xem. Mockup `mockups/key-budget-mobile.html`. (EXPERIENCE HV-11)
UX-DR364: **HV-11 Ngân sách — thực chi, đặt/sửa, Kỳ mới** (FR-26): thực chi = tổng Chi của Danh mục ở tab Báo cáo cùng khoảng; công tắc "Loại Giao dịch điều chỉnh" ở tab Báo cáo cũng áp cho tab Ngân sách, khi bật ghi "Đã loại Giao dịch điều chỉnh". Chủ hộ: "Sửa Ngân sách" (ẩn với người khác) → chọn Danh mục (danh sách, chạm một hàng `[ASSUMPTION]`) → màn con toàn phần (quay lại + "Ngân sách <Danh mục>", không bottom-nav): Danh mục, Kỳ, amount-input + bàn phím số (dòng kết quả trung tính), dòng "Sao từ Kỳ trước: X", nút "Lưu · X". Kỳ mới tự sao từ Kỳ trước, hiện "Sao từ Kỳ trước", sửa được. Sổ › Tổng kết hiện bản rút gọn; không có cảnh báo vượt (FR-29 là P2). (EXPERIENCE HV-11) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.16: nút chữ "Sửa" cạnh period-selector thay "Sửa Ngân sách" đầu màn; "Loại Giao dịch điều chỉnh" trong menu ⋮ của Báo cáo (UX-DR437).
UX-DR365: **HV-12 Ảnh** (FR-19): S11 chip "Ảnh" → chụp hoặc chọn nhiều; hàng photo-thumb, xoá từng ảnh trước khi lưu; S12: chạm ảnh → xem toàn màn có nút Trước / Sau, nhãn "Ảnh 2 trên 5" (vuốt cũng được), "Lưu về máy", "Đóng"; mọi Thành viên xem được. (EXPERIENCE HV-12)
UX-DR366: **HV-13 Nhắc ghi sổ hằng ngày** (FR-56): Cài đặt › Nhắc ghi sổ: công tắc (mặc định tắt) + giờ, theo Người dùng và thiết bị, chỉ Chủ hộ, Người ghi; chạm thông báo → S11 (qua S6 nếu khoá bật); nội dung không có số tiền, tên Tài khoản tiền/Quỹ. Android: thông báo cục bộ, chạy cả khi mất mạng, xin quyền khi bật. Web: xin quyền trình duyệt, chú thích "Có thể trễ hoặc không tới; cần mạng lúc đến giờ"; iPhone chưa thêm vào màn hình chính: công tắc tắt, lý do đọc được (iOS 16.4+). (EXPERIENCE HV-13)
UX-DR367: **HV-14 Widget ghi nhanh (S38)** (FR-22): nút Chi, Thu, Chuyển khoản nội bộ; tuỳ chọn hàng Mẫu (tối đa 4 `[ASSUMPTION]`); kích thước 4×1 (chỉ nút), 4×2 (có Mẫu) `[ASSUMPTION]`; nút → S11 đúng tab; Mẫu → S11 điền sẵn, Lưu bật nếu Mẫu có số tiền, không lưu thẳng từ widget `[ASSUMPTION — UX-Q10]`; khoá app bật → nút ghi mở form sau khi mở khoá; Người xem, Người ghi tạm khoá: không có nút ghi (chỉ tên app + "Chỉ xem"). (EXPERIENCE HV-14)
UX-DR368: **HV-14 Widget tổng (S39)** (FR-22): Thu, Chi, Còn lại của Kỳ hiện tại theo quy tắc tổng FR-25 (gồm ngoại lệ FR-50) và quyền xem FR-13, dòng Kỳ, không gồm Carry-over `[ASSUMPTION — UX-Q18]`; kích thước 2×1, 4×1 `[ASSUMPTION]`; chạm → Home; khoá app bật → không hiện số, "Mở khoá để xem". Chung hai widget: độ trong suốt ở Cài đặt › Hiển thị; nhãn đọc từng nút ("Ghi Chi"); không hiện Quỹ riêng của người khác; không có trên web (mục độ trong suốt ẩn trên web). Kiểu widget thứ ba của MM: UX-Q10. (EXPERIENCE HV-14)
UX-DR369: **HV-15 S24 Tài khoản tiền** (FR-7, FR-10; vị trí C, G): màn con của tab Hộ; net-worth-chart ở đầu; nhóm thu gọn/mở theo Người dùng; mỗi tài khoản tên, dòng loại, Số dư (âm có `−` + màu Chi, kể cả tổng nhóm); tắt "Tính vào tổng" → tag "Không tính vào tổng", không cộng vào tổng; bật Chuyển khoản tính như Chi → tag "Tính như Chi"; thẻ ghi nợ không có Số dư riêng, dòng phụ "Trừ vào <tài khoản liên kết>" `[ASSUMPTION]`; Chủ hộ: "Sắp xếp", tạo/đổi tên nhóm; cuối màn: nhóm "Đã ẩn (N)" (mặc định thu gọn) rồi lối vào S28. (EXPERIENCE HV-15) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.18, 4.19: gốc của tab Tài khoản; nút tạo/sắp xếp trên thanh trên; tài sản ròng thu gọn (UX-DR440, UX-DR442).
UX-DR370: **HV-15 S25 form Tài khoản tiền và xoá** (FR-7, FR-9, FR-10, FR-50): chọn loại trước, form đổi theo loại: thẻ tín dụng (Tài khoản thanh toán, ngày chốt sao kê, ngày thanh toán); thẻ ghi nợ (tài khoản liên kết); tiết kiệm/bảo hiểm/đầu tư/khoản vay (Chuyển khoản tính như Chi); Quỹ (Chung/Riêng). Trường chung: tên, tiền tệ, số dư ban đầu, nhóm, Tính vào tổng, Ẩn. Xoá: hộp thoại nêu số Giao dịch bị ảnh hưởng + danh sách Tài khoản tiền có Chuyển khoản với nó; sau xoá khôi phục được ở S28. (EXPERIENCE HV-15)
UX-DR371: **HV-15 S26 chi tiết và quyền** (FR-7): bộ chuyển Ngày / Tháng / Năm: Giao dịch, tổng vào, tổng ra, Số dư cuối mỗi khoảng; thẻ tín dụng → S27. Người ghi, Người xem: xem S24/S26, không có nút tạo/sửa (trừ Quỹ riêng của mình). (EXPERIENCE HV-15)
UX-DR372: **HV-15 S27 chi tiết thẻ tín dụng** (FR-9, FR-53): màn con (quay lại + tên thẻ; bottom-nav giữ tab cha); thứ tự: **Dư nợ** (mọi Chi chưa trả gồm phần Trả góp chưa đến hạn, có dòng giải thích) → **Số phải trả** của Chu kỳ sao kê đã chốt (giải thích: chu kỳ, phần Chi + phần Trả góp đến hạn, hạn trả) → nút chính "Trả <Số phải trả> từ <Tài khoản thanh toán>" + dòng "Mở Chuyển khoản … Sửa được số tiền trước khi lưu." → khối **Thẻ** chỉ đọc (sửa ở S25) → **Trả góp đang chạy** (nút "Gắn Trả góp"; mỗi khoản: tên, Danh mục · ngày mua · n phần × số tiền, "đã trả x/n · Còn lại X trên Y", "Sửa", "Tất toán sớm") → **Giao dịch gần đây** của thẻ. Dư nợ và Số phải trả không dấu, chữ trung tính; Số dư thẻ ở S24 vẫn là số âm. Mockup `mockups/key-credit-card-mobile.html`. (EXPERIENCE HV-15)
UX-DR373: **HV-16 Tự hoàn thành ghi chú** (FR-16): gõ ≥ 1 ký tự `[ASSUMPTION]` → tối đa 5 gợi ý từ ghi chú đã dùng (không gồm Quỹ riêng của người khác); chạm hoặc Enter → điền; số gợi ý được đọc ("3 gợi ý"); Cài đặt › "Xoá gợi ý ghi chú" → hộp thoại → chỉ áp cho người đó. (EXPERIENCE HV-16)
UX-DR374: **HV-17 Chuyển khoản vào Quỹ riêng của người khác** (FR-13): S11 tab Chuyển khoản, bộ chọn Đích có nhóm "Quỹ riêng của Thành viên khác", mỗi Thành viên một hàng; không có ở Nguồn; tiền vào Quỹ nhận mặc định; sau lưu dòng "Techcombank → Quỹ riêng của Lan"; ⇄ tắt; chủ Quỹ thấy tên Quỹ thật; quyền sửa/xoá theo §11. (EXPERIENCE HV-17)
UX-DR375: **HV-18 Điều chỉnh số dư** (FR-8, FR-10): S26 › "Điều chỉnh số dư" (chỉ Chủ hộ; cũng dùng cập nhật giá trị bất động sản, đầu tư); amount-input nhập số dư thực tế, hiện trước "Chênh lệch: +/− X" và Số dư mới; xác nhận tạo một Giao dịch điều chỉnh ngày hôm nay `[ASSUMPTION ngày]`, dòng có tag "Điều chỉnh". (EXPERIENCE HV-18)
UX-DR376: **HV-18 Công tắc loại Giao dịch điều chỉnh** (FR-8): tab Báo cáo có công tắc "Loại Giao dịch điều chỉnh khỏi Thu/Chi" ngay dưới thẻ tóm tắt, mặc định tắt; phạm vi `[ASSUMPTION]`: tóm tắt, breakdown, tab Xu hướng và thực chi tab Ngân sách; không đổi Sổ, Home, widget; khi bật chú thích thêm "Đã loại Giao dịch điều chỉnh"; theo phiên xem `[ASSUMPTION]`. (EXPERIENCE HV-18) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.16: là mục có dấu check trong menu ⋮ của Báo cáo, không còn công tắc dưới thẻ tóm tắt; khi bật `scope-note` thêm dòng (UX-DR437, UX-DR429).
UX-DR377: **HV-19 Tạo Quỹ riêng** (FR-13, FR-5): S29 › "Tạo Quỹ" → S25 loại = Quỹ; Chủ hộ chọn Chung hoặc Riêng, Người ghi chỉ Riêng; form: tên, tiền tệ, số dư ban đầu, nhóm (mặc định "Quỹ"), công tắc "Quỹ nhận mặc định" (bật sẵn nếu là Quỹ riêng đầu tiên), dòng giải thích quyền riêng tư `[ASSUMPTION câu chữ]`; sau tạo hiện ở S29, S24, bộ chọn S11 chỉ của chủ Quỹ, với private-fund-badge biến thể chủ Quỹ; nạp tiền = Chuyển khoản vào Quỹ; lưu trữ từ S25, bỏ lưu trữ ở nhóm "Đã lưu trữ" của S29. (EXPERIENCE HV-19)
UX-DR378: **HV-20 Khai lại sau khi nhập** (FR-30, FR-7, FR-9, FR-13, FR-16): màn kết thúc S35 liệt kê việc cần khai lại, mỗi mục liên kết tới đúng màn: cài đặt thẻ (S25), Tính vào tổng (S25), Chuyển khoản tính như Chi (S25), Trả góp đang chạy (HV-1 › Gắn), Giao dịch định kỳ (S32), Ngân sách (S18), Ghi chú theo ngày (Sổ), ảnh, Mẫu (S31); tự đánh dấu mục đã làm khi màn đích được lưu `[ASSUMPTION]`; xem lại sau này: UX-Q7. (EXPERIENCE HV-20)
UX-DR379: **HV-21 Đổi Vai trò, xoá Thành viên, chuyển quyền Chủ hộ** (FR-6): S22 (Chủ hộ): hộp thoại nêu hậu quả; Giao dịch của người bị xoá giữ tên Người tạo; "Chuyển quyền Chủ hộ" → xác nhận; Vai trò mới của Chủ hộ cũ là Người ghi `[ASSUMPTION]`. (EXPERIENCE HV-21)
UX-DR380: **HV-21 Rời Hộ, xoá Hộ** (FR-6, FR-31; vị trí H): cuối S21; Chủ hộ rời → phải chọn Chủ hộ mới trước; mọi người: cảnh báo Quỹ riêng của mình sẽ bị lưu trữ ẩn danh, không ai đọc được kể cả chính mình `[ASSUMPTION câu chữ]`; người cuối cùng rời = xoá Hộ, hai bước. Xoá Hộ (Chủ hộ): hai bước, nêu số Thành viên và dữ liệu bị xoá. (EXPERIENCE HV-21)
UX-DR381: **HV-21 Xoá tài khoản và rút lại đồng ý** (FR-31, CR-1, CR-10; vị trí J): Cài đặt › Tài khoản › Xoá tài khoản (3 chạm từ Home). Bước 1: dữ liệu bị xoá, dữ liệu giữ lại và thời hạn, Hộ nào sẽ bị xoá; với mỗi Hộ mình là Chủ hộ và còn người khác: chọn Chủ hộ mới (bỏ qua → quy tắc FR-31). Bước 2: xác nhận lần cuối. Còn thay đổi chưa đồng bộ: cảnh báo như S36. Sau xoá tên trên Giao dịch cũ thành "Thành viên cũ". Rút lại đồng ý (Cài đặt › Giới thiệu & pháp lý) dẫn vào cùng luồng. S8 dùng cùng luồng. (EXPERIENCE HV-21)

##### 14. Đồng bộ và offline

UX-DR382: Đọc/ghi qua bộ nhớ máy trước; tự đồng bộ khi có mạng; không có nút "Đồng bộ ngay" `[ASSUMPTION]`. (EXPERIENCE §Đồng bộ & offline; FR-20, NFR-1)
UX-DR383: Thay đổi của người khác hiện trong ≤ 5 giây khi cả hai có mạng, không cần kéo làm mới, không có thông báo trong app. (EXPERIENCE §Đồng bộ & offline; NFR-2)
UX-DR384: Dấu chờ: pending-pill chỉ trên máy người ghi; Home "N Giao dịch chờ đồng bộ"; sidebar "N thay đổi chờ đồng bộ"; ẩn khi N = 0; không bao giờ hiện câu "đã cập nhật tất cả". (EXPERIENCE §Đồng bộ & offline)
UX-DR385: Dải offline hiện khi mất mạng ở mọi màn, tự ẩn khi có mạng lại, thông báo một lần mỗi lần đổi. Ghi chú theo ngày và ảnh đồng bộ như Giao dịch. (EXPERIENCE §Đồng bộ & offline; FR-55, FR-19)
UX-DR386: Giao dịch định kỳ: lần lặp sinh trên máy của Thành viên được ghi khi mở app lúc có mạng; đến hạn lúc mọi máy offline thì sinh khi máy đầu tiên có mạng, đúng ngày giờ; người dùng không thấy bước sinh. (EXPERIENCE §Đồng bộ & offline; FR-17)
UX-DR387: Chuyển khoản vào Quỹ riêng của người khác lúc offline: lưu với đích "Quỹ riêng của Lan"; Quỹ thật xác định khi đồng bộ (Quỹ nhận mặc định lúc đó) `[ASSUMPTION — ghi chú kiến trúc]`. (EXPERIENCE §Đồng bộ & offline, §Sổ giả định)
UX-DR388: Xung đột và từ chối theo §8; Home gộp thành "N thay đổi cần xem lại". Đăng xuất (S36) không bao giờ âm thầm xoá thay đổi chưa đồng bộ. Quên PIN → đăng nhập lại, dữ liệu chưa đồng bộ được giữ. (EXPERIENCE §Đồng bộ & offline; FR-1, FR-2, FR-15)
UX-DR389: Bản web phải được mở một lần lúc có mạng mới ghi offline được. (EXPERIENCE §Đồng bộ & offline; FR-21)
UX-DR390: Safari iPhone — cảnh báo chưa đồng bộ lâu: khi Giao dịch chờ đồng bộ cũ nhất ≥ 24 giờ `[ASSUMPTION: N = 24 giờ]`, dòng chờ đồng bộ Home thành offline-banner biến thể cảnh báo, hiện ở mọi màn tới khi đồng bộ: "N Giao dịch chưa đồng bộ hơn 1 ngày. Mở OurMoney khi có mạng để đồng bộ."; chưa thêm vào màn hình chính: thêm câu "Safari có thể xoá dữ liệu nếu 7 ngày không mở" + nút "Thêm vào màn hình chính". S5 hiện một lần (K). (EXPERIENCE §Đồng bộ & offline; addendum §10)

##### 15. Responsive và nền tảng

UX-DR391: Compact (< 600dp): khung mobile một cột; S11 toàn màn có bàn phím số. (EXPERIENCE §Responsive & Platform)
UX-DR392: Medium (600–839dp): khung mobile (bottom-nav), nội dung giới hạn 680 ở giữa; Tài khoản tiền hai cột; máy tính bảng không phải mục tiêu P1. (EXPERIENCE §Responsive & Platform)
UX-DR393: Expanded (≥ 840dp): khung desktop với sidebar-nav; Sổ thành bảng (S14) với lọc nhiều điều kiện; form ghi là record-form-panel; hỗ trợ bàn phím vật lý. (EXPERIENCE §Responsive & Platform)
UX-DR394: Hỗ trợ dọc và ngang; lớp đổi theo bề rộng hiện tại; trạng thái (form đang nhập, bộ lọc) được giữ khi xoay hay đổi cỡ cửa sổ. (EXPERIENCE §Responsive & Platform)
UX-DR395: App Android: widget (HV-14); nhắc cục bộ chạy offline (HV-13); khoá PIN hoặc vân tay; ẩn nội dung ở màn đa nhiệm khi khoá bật; bảng chia sẻ hệ thống cho Lời mời và file xuất; cỡ chữ theo hệ thống. (EXPERIENCE §Responsive & Platform; FR-2)
UX-DR396: Web điện thoại (Android Chrome, Safari iPhone): ngang bằng §9.1 trừ widget; ghi từ Mẫu ≤ 3 thao tác; cài PWA; khoá PIN, sinh trắc qua WebAuthn khi có; nhắc ở mức cố gắng. (EXPERIENCE §Responsive & Platform; FR-16, FR-21)
UX-DR397: Giới hạn Safari iPhone được bù bằng UX: dữ liệu có thể bị xoá sau 7 ngày không mở nếu chưa thêm vào màn hình chính; thông báo/nhắc chỉ khi đã thêm và iOS ≥ 16.4; không có widget → bù bằng S5, cảnh báo chưa đồng bộ lâu và HV-13. (EXPERIENCE §Responsive & Platform; addendum §10)
UX-DR398: Web máy tính phục vụ đối chiếu (UJ-3): bảng, nhiều bộ lọc, thẻ tóm tắt theo Tài khoản tiền; chạy độc lập, không cần điện thoại. App iOS là P3, ngoài spine. (EXPERIENCE §Responsive & Platform; FR-21)

##### 16. Key Flows (end-to-end)

UX-DR399: **UJ-1 Minh chuyển cả nhà từ Money Manager sang trong một buổi tối** (Minh Chủ hộ, Android; Lan Người ghi, iPhone web) — chuỗi phải chạy được: (1) S1 "Tiếp tục với Google" → (2) S2 đồng ý → (3) S3 tên "Nhà Minh", ngày bắt đầu Kỳ = 5, VND → Home Hộ mới (Danh mục mặc định, chưa có Tài khoản tiền) → (4) Hộ › Cài đặt › Nhập (S35) → nguồn Money Manager → chọn file → (5) xem trước: số dòng hợp lệ, dòng lỗi kèm lý do; ánh xạ Danh mục và Tài khoản tiền (một tài khoản MM → Quỹ chung "Quỹ chi tiêu nhà") → (6) sửa ánh xạ, "Nhập N dòng" → thanh tiến độ → màn kết thúc có danh sách việc khai lại (HV-20) → (7) S21 "Tạo Lời mời" → Người ghi → bảng chia sẻ → Zalo → (8) Lan chạm link trên iPhone → bản web S4 → đăng nhập → đồng ý → vào Hộ → (9) Home của Lan hiện ngay đúng Số dư vừa nhập, chip "Người ghi" → (10) S5 hiện một lần, Lan ghim bản web. (EXPERIENCE §Key Flows › UJ-1)
UX-DR400: **UJ-1 ngoại lệ**: Danh mục lạ trong file → ở bước xem trước mỗi Danh mục lạ có hai lựa chọn tạo mới / gộp vào Danh mục có sẵn, không ghi gì trước khi xác nhận; file sai định dạng hoặc mất mạng khi nhập → §8 Nhập file (nút Nhập tắt khi offline); Lời mời hết hạn → S4 báo lý do. (EXPERIENCE §Key Flows › UJ-1)
UX-DR401: **UJ-2 Lan ghi tiền đi chợ dưới hầm không có sóng** (web đã ghim, offline) — chuỗi: (1) mở từ màn hình chính → S6 nhập PIN → (2) Home từ bộ nhớ máy + dải "Offline · sẽ đồng bộ khi có mạng" → (3) chạm Mẫu "Đi chợ" → S11 điền sẵn "Ăn uống › Đi chợ" + "Quỹ chi tiêu nhà", tiêu điểm ở ô số tiền, bàn phím số mở → (4) gõ `350` `000` `+` `42` `000` → "= 392.000 ₫" → (5) "Lưu · 392.000 ₫" → form đóng, snackbar "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng.", tiêu điểm về chip Mẫu; tổng 3 thao tác từ lúc mở khoá (gõ số = một thao tác `[ASSUMPTION]`) → (6) dòng mới đầu Giao dịch gần đây có pending-pill, Home "1 Giao dịch chờ đồng bộ" → (7) có mạng → pill biến mất, máy Minh thấy Giao dịch trong vài giây không cần làm mới → (8) Số dư "Quỹ chi tiêu nhà" cập nhật mọi thiết bị. Mockup: `key-quick-add-mobile.html` (bước 3–5), `key-home-mobile.html` (bước 2, 6). (EXPERIENCE §Key Flows › UJ-2)
UX-DR402: **UJ-2 ngoại lệ**: Minh và Lan cùng sửa khi cả hai offline → bản sửa muộn hơn được giữ; người kia thấy "Bản sửa của bạn không được giữ", S12 › Lịch sử sửa có cả hai phiên bản; app tự khoá khi đang gõ → mở khoá xong form còn nguyên. (EXPERIENCE §Key Flows › UJ-2)
UX-DR403: **UJ-3 Minh đối chiếu cuối kỳ trên laptop** — chuỗi: (1) Book (S14), chip Tài khoản tiền = Techcombank, Kỳ 05/11 – 04/12 → (2) thẻ tóm tắt Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra · Số dư cuối + bảng theo ngày → (3) so từng dòng với sao kê bằng ↑/↓, thấy thiếu khoản 2 triệu sang MoMo ngày 27/11 → (4) "Chuyển khoản" → ngăn form: Nguồn Techcombank, Đích MoMo, 2.000.000 ₫, mở Phí 3.300 ₫ (Danh mục "Phí"), đặt ngày 27/11 → Lưu → (5) hàng mới đúng thứ tự ngày, nhận tiêu điểm, có pill tới khi đồng bộ, hiện "Phí −3.300 ₫", thẻ tóm tắt tính lại (phí vào Chi Techcombank) → (6) Money accounts → S27: Dư nợ, Số phải trả của chu kỳ đã chốt gồm phần Trả góp "đã trả 3/6" → (7) "Trả 2.500.000 ₫ từ Techcombank" → S11 tab Chuyển khoản, Nguồn = Tài khoản thanh toán, Đích = thẻ, số tiền = Số phải trả, sửa được → Lưu → (8) Chuyển khoản 5.000.000 ₫ Techcombank → "Quỹ chi tiêu nhà" → (9) S16: breakdown Danh mục có dòng mang tên tài khoản bảo hiểm (Tính như Chi) và dòng "Phí", breakdown Quỹ (Thu · Chi · Nạp vào · Rút ra), rồi S18 → (10) Số dư khớp ngân hàng, ví, sao kê thẻ; tổng Chi không đếm trùng → (11) S19 → CSV, Kỳ này → lưu file; ngày 5 Kỳ mới tự bắt đầu. Mockup: `key-book-desktop.html`, `key-record-form-transfer-mobile.html`, `key-credit-card-mobile.html`, `key-period-report-mobile.html`, `key-budget-mobile.html`. (EXPERIENCE §Key Flows › UJ-3)
UX-DR404: **UJ-3 ngoại lệ**: Số dư vẫn lệch mà không tìm ra dòng thiếu → Chủ hộ dùng Điều chỉnh số dư (HV-18); đang offline → vẫn ghi được, dòng mới có pill. (EXPERIENCE §Key Flows › UJ-3)
UX-DR405: **UJ-5 Lan không quên tiền học của Bin** (Người ghi, điện thoại) — chuỗi: (1) Hộ › Giao dịch định kỳ (S32) → "Tạo" → tab Chi 3.000.000 ₫, "Giáo dục › Học phí", Techcombank, ghi chú "Học phí Bin", lặp mỗi 1 tháng vào ngày 10, cách hiện "vào đúng ngày" → Lưu → (2) không có nhắc ngày 9 ở P1 (FR-28 là P2) → (3) tháng 5 mở S32 › Lần lặp sắp tới → dòng tháng 6 → (4) chạm → "Bỏ qua lần này" → hộp thoại "Chỉ bỏ lần 10/06; chuỗi giữ nguyên" → xác nhận → (5) báo cáo tháng 6 không có học phí; lần tháng 7 vẫn trong danh sách sắp tới và tự xuất hiện trong sổ. (EXPERIENCE §Key Flows › UJ-5) **[Sửa 08/12/2026, bố cục gọn]** Từ Story 4.19: bước (1) đi ⚙ › Giao dịch định kỳ.
UX-DR406: **UJ-5 ngoại lệ**: đổi số tiền chỉ một lần → "Sửa lần này", chuỗi không đổi; bỏ qua cũng làm được từ dòng "Sắp tới" trong Sổ khi cách hiện là "từ đầu Kỳ" `[ASSUMPTION]`. UJ-4 và UJ-6 là P3, không thuộc spine. (EXPERIENCE §Key Flows › UJ-5)
UX-DR407: **category-icon.** Icon Danh mục Phosphor duotone trong vòng tròn 40px `surface-container-high`, glyph 22, nét chính `on-surface-variant`, lớp phụ `primary` 0.20 [ASSUMPTION]; chưa có icon hoặc khoá lạ → chữ cái đầu; Chuyển khoản → `swap_horiz` trên `surface-container-highest`. (DESIGN §Components "Nền chung") **[Sửa 10/12/2026, Sprint Change Proposal 10/12/2026]** Từ Story 4.21: không còn vòng trung tính + glyph `on-surface-variant` + lớp phụ `primary`; màu theo `category-icon` ba kiểu, mặc định theo họ màu của icon (`category-colors`), lớp phụ cùng màu 0.20 (UX-DR452, UX-DR453); DESIGN O-8 đã đóng.
UX-DR408: **category-icon-picker.** Hàng "Icon" trong form Danh mục (S30) mở sheet lưới 6/8 cột icon tuyển sẵn chia nhóm, ô 48, ô chọn viền `primary` + `check`, ô "Không icon", ô tìm (vi, en), nhãn trình đọc màn hình cho từng ô. (DESIGN §Components)
UX-DR409: **S41 Kết nối AI** — Cài đặt › Kết nối AI / Settings › AI connections: công tắc Hộ (Chủ hộ, mặc định tắt), danh sách kết nối, tạo mã (đồng ý riêng lần đầu, tên, hạn 30/90/365), thu hồi. FR-58. Phase P1. (EXPERIENCE §Kết nối AI)
UX-DR410: **S42 Đề xuất từ AI** — danh sách `proposal-card`, sửa trên thẻ, Xác nhận / Bỏ / Xác nhận tất cả; cảnh báo đã đổi sau đề xuất; hết hạn 7 ngày. FR-60. (EXPERIENCE §Kết nối AI)
UX-DR411: **S43 Trang cho phép kết nối** (OAuth, bản web) — tên ứng dụng AI, Hộ, quyền, Cho phép / Từ chối. FR-58. (EXPERIENCE §Kết nối AI)
UX-DR412: **proposal-card**, **proposal-banner** theo DESIGN §Components. (DESIGN)
UX-DR413: **token-reveal** — mã hiện một lần, Sao chép, hướng dẫn Claude Code / Claude Desktop. (DESIGN)
UX-DR416: **Ô nhập viền làm nhẹ** — mọi `text-field`, `date-time-field` và viền `amount-input` theo UX-DR32 mới: không nền, viền `outline-field` (sáng #879290, tối #5E7A76), bo `md`, nhãn nằm trong ô khi trống, ô chọn mở sheet dùng `chevron_right`. Áp dụng ở theme chung, không chỉnh riêng từng màn. (DESIGN §Colors, §Shapes, §Components; Sprint Change Proposal 07/12/2026)
UX-DR415: **Xoá Danh mục** — menu ⋮ trên hàng S30 và "Xoá Danh mục" cuối form sửa; không có Giao dịch → `confirm-dialog` (kể cả "Cũng xoá N Danh mục con"); có Giao dịch → màn con / hộp thoại: số Giao dịch, hàng "Chuyển sang" (picker cùng loại, không chính nó và con; Danh mục con chọn sẵn cha), dòng tóm tắt gồm Mẫu, Định kỳ, Quỹ riêng, Ngân sách, nút "Chuyển và xoá"; snackbar có "Hoàn tác"; Danh mục đã xoá không chuyển hiện "(đã xoá)". FR-12. (EXPERIENCE HV-22, §State)
UX-DR416: **S44 Thông báo ghi nhanh** (Android, FR-22): Cài đặt › Ghi nhanh › công tắc "Thông báo ghi nhanh" (Chủ hộ, Người ghi; mặc định tắt [ASSUMPTION]; theo thiết bị); thông báo kênh "Ghi nhanh" mức thấp, `ongoing`, "OurMoney" / "Chạm để ghi một khoản", nút Chi · Thu · Chuyển khoản; không số tiền, không tên; hiện lại sau khởi động lại, cập nhật app, và lần mở app kế tiếp nếu bị vuốt bỏ; luồng xin quyền dùng chung với nhắc. (EXPERIENCE HV-23)
UX-DR417: **S45 Ô Cài đặt nhanh "Ghi Chi"** (Android, FR-22): ô hành động, icon đơn sắc, mở S11 tab Chi (mở khoá máy trước); "Thêm ô vào Cài đặt nhanh" trong Cài đặt › Ghi nhanh (Android 13+); không được ghi → ô không dùng được, dòng phụ "Chỉ xem". (EXPERIENCE HV-23)
UX-DR418: **S46 Lối tắt biểu tượng app** (FR-22, FR-21): Android nhấn giữ biểu tượng → "Ghi Chi", "Ghi Thu", "Chuyển khoản", ghim được; bản web đã cài (Android Chrome) → "Ghi Chi", "Ghi Thu" từ `shortcuts` của manifest; iPhone không có. (EXPERIENCE HV-23)
UX-DR419: **Lối vào ghi nhanh từ ngoài app** (FR-22, FR-56, FR-2, FR-5): mọi bề mặt ngoài app (widget, nhắc, thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt) chỉ mở S11, qua S6 nếu khoá bật; chưa đăng nhập → S1, chưa có Hộ → S3, Người xem / Người ghi tạm khoá → Home + snackbar "Vai trò Người xem không ghi được Giao dịch"; nhãn đọc "Ghi Chi", "Ghi Thu", "Ghi Chuyển khoản". (EXPERIENCE HV-23, §State)
UX-DR420: **Nút "Ghi ngay" trên nhắc ghi sổ** (Android, FR-56): nút hành động duy nhất của thông báo nhắc, mở S11 tab Chi. (EXPERIENCE HV-13)
UX-DR421: **button-secondary** — nút phụ có viền: không nền, viền 1px `outline`, chữ và icon `primary`, `label-lg`, radius `lg`, minHeight 48, padding `0 space-md`, rộng theo nhãn; màu theo chủ đề màu đang chọn (Story 1.11), sáng lẫn tối; không màu Thu/Chi; tiêu điểm chỉ là `focus-ring`. (DESIGN §Components; Sprint Change Proposal 08/12/2026)
UX-DR422: **Nút ghi nhanh ở Home (phương án B)** — `quick-record-button`: thứ tự "+ Ghi khoản chi" (nút chính, nền `primary`, chữ `on-primary`, không bóng) · "+ Thu" · "⇄ Chuyển khoản" (nút phụ UX-DR421); icon `add`, `add`, `swap_horiz` cỡ 20 theo màu chữ của nút; mỗi nút rộng theo nhãn, căn trái, cách nhau `space-sm`, không kéo giãn trên màn rộng; một hàng nếu vừa, không vừa thì nút chính dòng 1, hai nút phụ dòng 2 [Vuong xác nhận 08/12]; không khung chung, không gradient, không mũi tên ↑/↓; tiêu điểm bàn phím chỉ là `focus-ring`, không đổi nền; nhãn đọc "Ghi khoản chi", "Ghi khoản thu", "Ghi Chuyển khoản" [Vuong xác nhận 08/12]; heading "Ghi nhanh" giữ nguyên; chỉ hiện với Thành viên được ghi (FR-5). (DESIGN `quick-record-button`; EXPERIENCE §IA › Home, §Component Patterns; Sprint Change Proposal 08/12/2026) **[Thay 10/12/2026, Sprint Change Proposal 10/12/2026]** Story 4.20 thay phương án B ở Home bằng phương án A ba ô bằng nhau (UX-DR450); nhãn đọc và heading "Ghi nhanh" giữ nguyên.
UX-DR423: **Nút "+ Ghi giao dịch" trên sidebar (phương án D)** — `sidebar-record-button` (expanded): cố định trong `sidebar-nav` dưới household-switcher, trên mục Home, ở mọi màn; nền `primary`, chữ và icon `add` `on-primary`, `label-lg`, cao 56, radius `lg`, rộng theo nhãn, không bóng; mở `record-form-panel` tab Chi (ngăn bên trên Book, hộp thoại ở màn khác); ẩn với Người xem, Người ghi tạm khoá, không để lại khoảng trống; nhãn đọc "Ghi giao dịch"; thuộc khung điều hướng nên không tính vào giới hạn "một nút chính mỗi màn" [Vuong xác nhận 08/12]. (DESIGN `sidebar-record-button`; EXPERIENCE §IA › Khung điều hướng; Sprint Change Proposal 08/12/2026)
UX-DR424: **Nút đầu trang Book (desktop)** — `book-header-actions` (S14, expanded), căn phải theo thứ tự đọc Xuất (menu ⋮ hiện có) · "Chuyển khoản" (UX-DR421, icon `swap_horiz`) → `record-form-panel` tab Chuyển khoản · "+ Giao dịch mới" (nút chính `primary` / `on-primary`, không bóng) → tab Chi; hai nút ghi ẩn với Người xem, Người ghi tạm khoá, Xuất vẫn còn; compact/medium không có (đã có [+]). (DESIGN `book-header-actions`; EXPERIENCE §Bàn phím trên desktop; Sprint Change Proposal 08/12/2026)
UX-DR425: **Tiêu đề ngày kiểu Money Manager** — `day-group-header` (Sổ › Ngày, danh sách ngày dưới Lịch, S26, S27): một hàng cao ≥ 48, padding `space-sm space-md`; trái: số ngày `headline-lg` (`on-surface`, hôm nay `primary`), chip thứ viết tắt `label-sm` bo `rounded.sm` (vi CN, T2…T7; en Sun, Mon…Sat) — Chủ nhật `error-container` / `on-error-container`, Thứ Bảy `primary-fixed` / `on-primary-fixed-variant` (theo chủ đề màu), ngày thường `surface-container-highest` / `on-surface-variant` —, tháng.năm `body-sm` `on-surface-variant` ("11.2026"), "Hôm nay" `label-md` `primary` khi là hôm nay; phải: Thu rồi Chi `label-md` tabular-nums có dấu cả khi 0, màu theo cặp Người dùng chọn (`income-text`, `expense-text`), căn phải và thẳng cột số tiền của `transaction-row`; biến thể S26/S27: Tiền vào / Tiền ra + "Số dư cuối ngày" `body-sm`; ở hẹp / chữ lớn cụm tổng xuống dòng, không cắt; không token màu hay typography mới; ngoài phạm vi: gom hàng của ngày vào một thẻ. (DESIGN `day-group-header`; EXPERIENCE §Component Patterns; Sprint Change Proposal 08/12/2026, tiêu đề ngày)
UX-DR426: **Chạm tiêu đề ngày để ghi** — với Thành viên được ghi, chạm cả tiêu đề ngày hoặc Enter/Space mở S11 (expanded: `record-form-panel`) tab Chi, `occurred_on` = ngày đó, `occurred_at` = ngày đó + giờ phút hiện tại (chỉ để sắp xếp); icon `add_circle` 20 `primary` cuối cụm trái `[Vuong xác nhận 08/12: vị trí]`; hover/nhấn nền `surface-container-low`, tiêu điểm `focus-ring`; tiêu đề vẫn là heading và thêm vai trò nút, hành động "Ghi giao dịch ngày 28/11/2026"; đóng form → tiêu điểm về tiêu đề; Người xem, Người ghi tạm khoá: chỉ heading, không icon, không chạm; không mở S15 Ghi chú theo ngày; S14 (`book-table`) không có tiêu đề ngày nên không có lối này. Theo Money Manager (FR-25). (EXPERIENCE §Component Patterns, §S11, §Accessibility Floor; Sprint Change Proposal 08/12/2026, tiêu đề ngày)
UX-DR427: **Điền sẵn Tài khoản tiền ở S26/S27** — mọi lối ghi trong chi tiết Tài khoản tiền (S26, gồm Quỹ; S27 thẻ tín dụng): [+] (compact/medium), "+ Ghi giao dịch" trên sidebar (expanded, UX-DR423), tiêu đề ngày (UX-DR426) mở S11 với Tài khoản tiền đó: Chi/Thu là Tài khoản tiền của Giao dịch, Chuyển khoản là Nguồn (Đích trống); tiêu đề ngày điền thêm ngày; Tài khoản tiền đã ẩn / Quỹ đã lưu trữ: không điền, form mở với mặc định, không thông báo `[Vuong xác nhận 08/12]`; Sổ đang lọc theo Tài khoản tiền không điền `[Vuong xác nhận 08/12]`; mở có điền sẵn không mở bản nháp đang giữ, như Mẫu `[Vuong xác nhận 08/12]`; `openRecordForm` thêm `date`, `accountId`, route trong app thêm query `date`, `account`; lối vào từ ngoài app (AD-28) không đổi. Theo Money Manager (FR-7, FR-11). (EXPERIENCE §S11 › Điền sẵn theo ngữ cảnh, HV-15; Sprint Change Proposal 08/12/2026, tiêu đề ngày)
UX-DR428: **summary-strip** (Story 4.13, 4.14, 4.16, 4.18) — một hàng Thu · Chi · Còn lại thay thẻ tổng to ở Sổ (mọi cách xem trừ Notes), "Tổng của kết quả", Báo cáo › tab Báo cáo, S26/S27 (Tiền vào · Tiền ra · Số dư cuối), S14 (trên bảng): nền `surface-container-low`, `rounded.md`, minHeight 56, nhãn `label-md` `on-surface-variant`, số `currency-body` `income-text` / `expense-text` / `on-surface`; không lặp dải ngày; Còn lại gồm Carry-over chỉ ở Ngày, Lịch, Tổng kết (HV-9); kết quả lọc thêm "N Giao dịch khớp"; ≥ 130% xếp dọc; đọc một nhóm "Thu kỳ này …, Chi kỳ này …, Còn lại …" rồi câu phạm vi đầy đủ. FR-24, FR-25, FR-7. (DESIGN `summary-strip`; EXPERIENCE §Component Patterns; Sprint Change Proposal 08/12/2026, bố cục gọn)
UX-DR429: **scope-note** (Story 4.13; Vuong chốt 08/12/2026) — mọi chú thích phạm vi FR-13/FR-24/FR-50 (Home, Sổ, Báo cáo, Xu hướng, Ngân sách, "Tổng của kết quả", S14) là một dòng `body-sm` "Không gồm Chuyển khoản, Quỹ riêng người khác" (Ngân sách: "Không gồm Quỹ riêng người khác") + nút ⓘ 20 (vùng chạm 48, đọc "Giải thích con số"); nhãn đọc của dòng là câu đầy đủ; ⓘ mở sheet/hộp thoại "Con số này gồm gì" (câu đầy đủ + "Phí chuyển khoản tính là Chi." + "Đã loại Giao dịch điều chỉnh." khi bật); luôn hiện; widget S39 giữ câu HV-14. FR-13, FR-24, FR-50. (DESIGN `scope-note`; EXPERIENCE §Component Patterns)
UX-DR430: **day-group và transaction-row gọn** (Story 4.13, theo Money Manager) — Sổ › Ngày (cả dưới Lịch và kết quả lọc), S26, S27: mỗi ngày một khối `surface-container-lowest` `rounded.md` bóng `level-1-row`: tiêu đề ngày (UX-DR425/426) → Ghi chú theo ngày → hàng cách nhau đường `outline-variant` thụt 64; khối cách nhau `space-sm`; Home › Giao dịch gần đây một khối không tiêu đề; hàng hai tầng minHeight 56, icon 36; Carry-over ngoài khối; khối và đường không đọc. FR-25. (DESIGN `day-group`, `transaction-row`) *Đổi bởi Story 24.14: Sổ và S26/S27 dùng khối phẳng hết chiều ngang, dải ngày mới.*
UX-DR431: **Kỳ gọn** (Story 4.13) — period-selector bỏ dòng chú thích dưới khoảng ("Kỳ bắt đầu ngày N" vào sheet "Khoảng báo cáo"); Period card ở Home thành biến thể gọn: dòng đầu "Kỳ này · 05/11 – 04/12/2026 · Ngày 24/30" là heading, Còn lại, ô Thu/Chi không icon, `scope-note`, cao ≤ ~180 ở 360 × 800. FR-23, FR-24. (DESIGN `period-selector`, `summary-card`)
UX-DR432: **Đầu Sổ ghim trên điện thoại** (Story 4.14) — `book-toolbar` ba hàng: view-switcher; khoảng + 🔍 + Bộ lọc (huy hiệu số khi đang lọc); `summary-strip`; ghim khi cuộn, không ghim khi cao hơn 40% cửa sổ `[ASSUMPTION]`; 🔍 mở ô tìm một hàng; Bộ lọc mở sheet sáu trường theo thứ tự FR-25; chỉ chip của trường đang lọc; ở 360 × 800 đầu Sổ ≤ 180, ngày đầu ≤ y 260. FR-25. (DESIGN `book-toolbar`; EXPERIENCE §Component Patterns) *Đổi bởi Story 24.14: bộ chuyển cách xem cuộn đi, chỉ khoảng và tổng ghim; chung với S26/S27.*
UX-DR433: **Đầu Book trên máy tính** (Story 4.14) — một hàng khoảng · ô tìm 320 · "Bộ lọc (n)" (popover) · `book-header-actions`; chip đang lọc hàng dưới; dải tổng / thẻ theo Tài khoản tiền **trên** hàng tiêu đề bảng (dính); không còn dải ở chân bảng; ở 1280 × 800 hàng tiêu đề bảng ≤ y 220, thấy ≥ 10 hàng. FR-25. (DESIGN `book-toolbar`, `book-table`)
UX-DR434: **Home theo việc hay làm** (Story 4.15) — thứ tự Period card gọn → (banner AI) → Ghi nhanh → Mẫu → Giao dịch gần đây → Số dư; Số dư mỗi nhóm một hàng mặc định thu gọn (trạng thái riêng với S24 `[ASSUMPTION]`), chạm mở tại chỗ, tổng, "Xem Tài khoản tiền"; heading phần `label-lg`; ≥ 3 hàng Giao dịch gần đây trên màn đầu ở 360 × 800. FR-7, FR-16. (EXPERIENCE §IA › Home) **[Sửa 08/12/2026, thông báo chung]** Story 12.9: banner thông báo chung nằm sau banner AI, trước Ghi nhanh (UX-DR448).
UX-DR435: **page-layout desktop** (Story 4.15) — expanded: nội dung tối đa 1200, màn một cột giữ cột đọc 680; Home hai cột 7 : 5 khi nội dung ≥ 960 `[ASSUMPTION]` (trái: Period card, Ghi nhanh, Mẫu, Giao dịch gần đây; phải: Số dư, nhóm mặc định mở `[ASSUMPTION]`); đọc hết cột trái rồi cột phải. (DESIGN `page-layout`, §Layout)
UX-DR436: **Báo cáo số liệu lên trước** (Story 4.16) — S16: tabs → period-selector → `summary-strip` (+ `scope-note`) → segmented-tabs → biểu đồ (đỉnh ≤ y 320 ở 360 × 800) → danh sách; không thẻ tóm tắt to; tab Danh mục chọn Chi/Thu bằng ô của dải (mặc định Chi, vạch chọn 3px `primary`, đọc "Chi, đã chọn"), không còn bộ chuyển riêng. FR-24. (DESIGN `summary-strip`, `segmented-tabs`)
UX-DR437: **Nút quản lý lên thanh trên** (Story 4.16, 4.18) — Báo cáo: menu ⋮ "Xuất" + mục check "Loại Giao dịch điều chỉnh khỏi Thu/Chi"; Ngân sách: nút chữ "Sửa" (Chủ hộ) cuối hàng period-selector, dòng đầu ≤ y 260; S24 "+" và ⋮ (Tạo nhóm, Sắp xếp); S26/S27 "Sửa" và ⋮ "Điều chỉnh số dư"; S29 "+"; S21 `person_add` "Tạo Lời mời"; theo Vai trò như nút cũ; trạng thái trống vẫn có hành động. FR-4, FR-5, FR-7, FR-8, FR-13, FR-26. (EXPERIENCE §IA › Đầu màn dành cho số liệu)
UX-DR438: **S12 hành động trên thanh trên** (Story 4.17; Vuong chốt 08/12/2026) — chạm hàng vẫn mở S12; thanh trên Sửa (`edit`) · Sao chép (`content_copy`, khi có Story 11.1) · Xoá (`delete`), đọc "Sửa/Sao chép/Xoá Giao dịch"; bỏ nút ở chân màn và dòng "Người sửa cuối" (vẫn có trong Lịch sử sửa); quyền như cũ. Hành vi Money Manager (chạm hàng mở thẳng form sửa?) còn phải kiểm trên máy. FR-14, FR-15, FR-51. (EXPERIENCE §Danh mục bề mặt, §Accessibility)
UX-DR439: **S11 gọn** (Story 4.17; Vuong chốt 08/12/2026) — thứ tự số tiền → Danh mục → Tài khoản tiền → Ghi chú → Ngày giờ → điều kiện (Chuyển khoản: số tiền → Nguồn → ⇄ → Đích → Ghi chú → Ngày giờ → Phí); bảng Danh mục tự mở khi gõ xong số tiền ("Xong" của bàn phím số, hoặc Enter/Tab với bàn phím vật lý) cho mọi người, không có cài đặt, chỉ tab Chi/Thu khi Danh mục trống và số hợp lệ khác 0, một lần mỗi form, không bao giờ khi `MediaQuery.accessibleNavigation` (web không biết: giới hạn đã biết `[ASSUMPTION]`); picker Danh mục cao ≥ 60%, có ô tìm khi > 12 Danh mục. FR-12, FR-14, FR-16. (EXPERIENCE §S11 › Tự mở Danh mục; DESIGN `picker-sheet`)
UX-DR440: **S24/S26 gọn** (Story 4.18) — S24: hàng tài sản ròng thu gọn có chevron, chạm mở biểu đồ (< 3 Kỳ không biểu đồ), nhóm đầu ≤ y 220; S26/S27: Số dư → Ngày/Tháng/Năm → period-selector → `summary-strip` Tiền vào · Tiền ra · Số dư cuối → khối ngày (khối đầu ≤ y 330). FR-7, FR-8, FR-10. (DESIGN `net-worth-chart`; EXPERIENCE HV-15)
UX-DR441: **settings-row** (Story 4.18) — S34 và S23 (và hub S20, Story 4.19): hàng "tên / giá trị hiện tại" minHeight 56, `body-lg` + `body-md` `on-surface-variant`, chevron; heading nhóm `label-lg` `primary`; chạm mở sheet/hộp thoại chọn một, áp ngay, tiêu điểm về hàng; công tắc giữ ở cuối, chạm cả hàng; đọc "Ngôn ngữ, Tiếng Việt, nút". (DESIGN `settings-row`)
UX-DR442: **Tab Tài khoản** (Story 4.19; Vuong chốt 08/12/2026, theo Money Manager) — bottom-nav Trang chủ · Sổ · [+] · Báo cáo · Tài khoản (icon `account_balance_wallet`); tab mở S24 với `segmented-tabs` Tài khoản tiền · Quỹ (Quỹ = S29); chi tiết mở trong tab; mọi Vai trò thấy. Đóng phần nhãn thanh dưới của UX-Q5. FR-7, FR-13. (EXPERIENCE §IA › Khung điều hướng) **[Sửa 31/12/2026]** Từ Story 24.15: thanh dưới là Sổ · Báo cáo · [+] · Tài khoản · Cài đặt.
UX-DR443: **Nút ⚙ "Hộ và Cài đặt"** (Story 4.19) — compact/medium: nút icon `settings` cuối `top-app-bar` ở màn gốc mọi tab (chọn bánh răng thay ảnh đại diện vì hub chủ yếu là việc của Hộ, và Money Manager dùng bánh răng); mở hub S20 toàn màn không bottom-nav `[ASSUMPTION]`, thứ tự Thành viên & Lời mời · Cài đặt Hộ · Danh mục · Mẫu · Định kỳ · Thùng rác · Cài đặt (`settings-row`); expanded: mục sidebar "Hộ và Cài đặt", không có ⚙ trên thanh; S37 vẫn 3 chạm (⚙ › Cài đặt › Xoá tài khoản). FR-5, CR-10. (EXPERIENCE §IA) **[Sửa 08/12/2026, Đám tiệc]** Epic 15 thêm mục Đám tiệc giữa Cài đặt Hộ và Danh mục (UX-DR497). **[Sửa 13/12/2026, Ăn uống]** Epic 21 thêm mục Ăn uống ngay sau Đám tiệc, chỉ hiện khi Hộ bật module (riêng Chủ hộ luôn thấy) (UX-DR510). **[Sửa 31/12/2026]** Từ Story 24.15: bỏ nút ⚙ ở thanh trên; hub S20 là tab "Cài đặt" của thanh dưới.
UX-DR444: **Route sau khi đổi điều hướng** (Story 4.19) — `AppDestination.accounts` `/accounts` (đoạn Quỹ `/accounts/funds`, chi tiết `/accounts/<id>`) thay `household`; hub `/household` là route toàn màn ngoài shell, màn con giữ path `/household/<x>`; chuyển tiếp `/household/accounts[/<id>]` → `/accounts[/<id>]`, `/household/funds` → `/accounts/funds`; AD-28 (`/transaction/new/<kind>`), widget, thông báo, lối tắt không đổi; cổng `redirect` áp như cũ. AD-28. (Spine không đổi)
UX-DR445: **announcement-banner** (Story 12.9, FR-61) — thẻ phẳng `surface-container-low`, viền 1px `outline-variant`, bo `rounded.md`, padding `space-sm-md space-md`, minHeight 72, không bóng: icon `campaign` 24 `primary`; tiêu đề `label-lg` `on-surface`; nội dung `body-md` `on-surface-variant`; CTA tuỳ chọn `button-text` căn trái dưới nội dung; ✕ `close` 24 `on-surface-variant` vùng chạm 48 ở góc trên cuối; chữ thường, xuống dòng ở cỡ chữ lớn; theo chủ đề màu, sáng lẫn tối; không amber, không `error-container`, không màu Thu/Chi, không ảnh; không token mới. (DESIGN frontmatter `announcement-banner`, §Components, Do's and Don'ts)
UX-DR446: **Cài đặt › Thông báo** (S34, Story 12.9) — nhóm "Thông báo" ngay sau Ghi nhanh (sau Nhắc ghi sổ khi Ghi nhanh ẩn) `[ASSUMPTION]`, một `settings-row` công tắc "Thông báo từ OurMoney" + dòng phụ "Tin mới và ưu đãi từ OurMoney. Không chứa dữ liệu sổ của bạn."; mọi Vai trò; Android và web; theo thiết bị, mặc định bật `[ASSUMPTION]`; chỉ tắt thông báo đẩy. Chưa có quyền: công tắc tắt + "Cần cho phép thông báo để nhận tin từ OurMoney", chạm bật → luồng quyền của HV-23; từ chối / bị tắt sau → như UX-DR279; Safari iPhone chưa thêm vào màn hình chính → lý do + cách thêm (UX-DR397). Không xin quyền lúc mở app. FR-61, FR-56. (EXPERIENCE §Thông báo chung từ OurMoney, Nội dung S34)
UX-DR447: **S47 Thông báo chung (đẩy)** (FR-61) — Android kênh "Thông báo chung" (en "Announcements"), mức mặc định `[ASSUMPTION]`, riêng với nhắc và "Ghi nhanh"; web thông báo trình duyệt mức cố gắng; nội dung theo Ngôn ngữ giao diện (mỗi ngôn ngữ một topic); app đang mở vẫn hiện `[ASSUMPTION]`; chạm → Trang chủ, Sổ, Báo cáo, Tài khoản hoặc màn Gói trả phí kèm ưu đãi (P3), còn lại / chưa có → Trang chủ; cổng như UX-DR419 (S1, S3, S6); không mở trang web ngoài. (EXPERIENCE §Danh mục bề mặt S47, §Thông báo chung từ OurMoney)
UX-DR448: **Vị trí banner ở Home** (Story 12.9) — sau Period card và banner đề xuất từ AI (nếu có), trước "Ghi nhanh" (thứ tự UX-DR434); expanded: cột trái cùng vị trí (UX-DR435); chỉ ở Home, một banner tại một thời điểm, không chặn thao tác. (EXPERIENCE §IA › Home, Component Patterns)
UX-DR449: **Hành vi banner** (Story 12.9) — hiện khi thông báo hợp lệ, trong khoảng bắt đầu–kết thúc (giờ máy), Hộ thuộc nhóm nhận (mọi người · Gói Miễn phí · Gói trả phí), chưa bị ẩn trên máy; ✕ "Ẩn thông báo" ẩn mã đó trên máy (không đồng bộ `[ASSUMPTION]`), tiêu điểm sang "Ghi nhanh"; CTA không tự ẩn `[ASSUMPTION]`; hết hạn / bị gỡ → mất khi Home dựng lại; offline dùng cấu hình gần nhất; sai hoặc quá dài (60 / 160 / 24 ký tự) → không banner; tiếng Anh trống → tiếng Việt; trình đọc màn hình đọc một vùng "Thông báo từ OurMoney. <tiêu đề>. <nội dung>", không live region `[ASSUMPTION]`; thống kê chỉ mang mã thông báo. FR-61. (EXPERIENCE §Thông báo chung từ OurMoney)
UX-DR450: **quick-entry-tile — Ghi nhanh ba ô** (Story 4.20; Vuong chốt 10/12/2026, phương án A) — Home › "Ghi nhanh": một hàng ba ô bằng nhau Chi | Thu | Chuyển, cách `space-sm`, viền 1px `outline-variant`, bo `rounded.lg`; điện thoại: vòng tròn 44 trên nhãn `label-lg` ("Chi", "Thu", "Chuyển"), cao tối thiểu 88; expanded: icon bên trái nhãn, nhãn đầy đủ "Ghi khoản chi", "Thu", "Chuyển khoản", ba ô tổng tối đa 640, cao tối thiểu 64; Chi: `remove` màu `surface-container-lowest` trên vòng đặc `expense`, ô phủ `expense` 8% (tối 12%), viền `expense` 40%, nhãn `expense-text`; Thu: `add` `income-text` trên vòng `income` 12% (tối 16%); Chuyển: `sync_alt` `primary` trên vòng `primary` 12/16%; glyph weight 400; mỗi ô là nút mở S11 đúng tab, không có trạng thái chọn, tiêu điểm chỉ `focus-ring`; nhãn đọc như UX-DR422; cỡ chữ lớn: nhãn xuống dòng trong ô, không thành hai hàng; ẩn với Người xem, Người ghi tạm khoá. FR-5, FR-16. (DESIGN `quick-entry-tile`; EXPERIENCE §IA › Home, Component Patterns; mockup `mockups/quick-entry-options.html`)
UX-DR451: **Sổ rõ hơn ở chế độ tối** (Story 4.20) — khối `day-group` (Sổ › Ngày, danh sách dưới Lịch, kết quả tìm/lọc, S26, S27, Home › Giao dịch gần đây) ở chế độ tối nền `surface-container` thay `surface-container-lowest` (vốn tối hơn nền màn `surface` ở mọi chủ đề flex), tỷ lệ độ chói khối / nền màn ≥ 1.12 ở 5 chủ đề miễn phí (deepBlue 1.15); hàng đang chọn và hover/nhấn của tiêu đề ngày trong khối `surface-container-high`; tên Danh mục `on-surface` `label-lg` (600), số tiền 600, ghi chú và meta `on-surface-variant` không giảm độ mờ (deepBlue tối 9.28:1); chế độ sáng không đổi; thẻ khác chưa đổi [ASSUMPTION — DESIGN O-12]. FR-25. (DESIGN `day-group`, `transaction-row`, `day-group-header`; Colors › Bề mặt thẻ ở chế độ tối; mockup `mockups/book-contrast-options.html`)
UX-DR452: **Bảng màu icon Danh mục** (Story 4.21; Vuong chốt 10/12/2026) — chín họ `category-colors` (amber, sand, teal, sky, indigo, violet, pink, green, slate; mỗi họ một mã sáng và một mã `-dark`), cùng độ sáng và độ đậm dịu; xanh lá chỉ cho Danh mục Thu; không họ đỏ; vòng = màu họ 12% (sáng) / 16% (tối) trên nền thẻ, glyph màu họ, lớp phụ duotone cùng màu 0.20, không bao giờ vòng đặc bão hoà; mỗi icon của catalog thuộc đúng một họ; glyph / vòng ≥ 3:1 ở mọi chủ đề miễn phí, sáng lẫn tối (đo 10/12/2026: thấp nhất 4.32 sáng, 5.32 tối). FR-12, FR-25. (DESIGN frontmatter `category-colors`, Colors › Màu icon Danh mục; mockup `mockups/category-icon-palette.html`)
UX-DR453: **category-icon ba kiểu** (Story 4.21) — Theo danh mục (mặc định; họ màu của icon; không icon hoặc khoá lạ → chữ cái đầu màu slate; Chuyển khoản `swap_horiz` slate; Danh mục Chi có icon họ green → slate) · Theo loại giao dịch (Chi glyph `expense-text` trên `expense` nhạt, Thu `income-text` trên `income` nhạt, Chuyển khoản `primary` trên `primary` nhạt) · Đơn sắc (vòng đặc `surface-container-highest`, glyph `on-surface`); màu không lưu trên Danh mục, Danh mục cũ có màu ngay; trình đọc màn hình bỏ qua icon. FR-12, FR-25. (DESIGN `category-icon`)
UX-DR454: **Cài đặt › Hiển thị › Màu icon danh mục** (S34, Story 4.21) — `settings-row` ngay sau "Chủ đề màu"; sheet (expanded: hộp thoại) ba lựa chọn radio có mô tả và hàng xem trước năm icon thật; "Theo danh mục" có nhãn "Mặc định"; chọn là áp ngay mọi màn, tiêu điểm về hàng; theo Người dùng, lưu `users/{uid}.category_icon_style` (`by_category` | `by_kind` | `mono`), đồng bộ giữa các thiết bị của người đó, không ảnh hưởng Thành viên khác; giá trị lạ → hiện Theo danh mục, không xoá; mọi Vai trò, Android và web. FR-25, FR-43. (EXPERIENCE §Danh mục bề mặt › Màu icon Danh mục)
UX-DR455: **Nơi áp màu icon Danh mục** (Story 4.21) — mọi chỗ vẽ icon Danh mục: hàng Giao dịch (Sổ, Giao dịch gần đây, S26, S27, kết quả tìm/lọc), picker Danh mục (S11, Bộ lọc, Danh mục phí), S30 (form và bộ chọn icon), danh sách và chú giải "Chi tiết theo Danh mục" của Báo cáo, Ngân sách, Thùng rác; biểu đồ (thanh xếp chồng, chấm chú giải) giữ `chart-*` [ASSUMPTION — UX-Q28, Vuong chưa quyết]. FR-12, FR-24. (DESIGN `category-icon`, O-11)
UX-DR456: **event-card, event-chip, event-summary, guest-row, biểu đồ Đám tiệc** theo DESIGN §Components › Đám tiệc; không token màu hay chữ mới; tổng kết hiện Thu, Chi, Tổng = Thu − Chi (dương `income-text`, âm `expense-text`, 0 trung tính), không chữ "lời/lỗ". (DESIGN)
UX-DR457: **Riêng tư Đám tiệc** — khoản Thu/Chi gắn Đám tiệc trong Quỹ riêng của người khác không có dòng, không vào tổng; chú thích "Không gồm Quỹ riêng của người khác" luôn hiện trên tổng kết; Khách mời cả Hộ thấy, kể cả Người xem (Vuong xác nhận 08/12). FR-13, FR-64. (EXPERIENCE §Quyền riêng tư)
UX-DR458: **S52 Chi tiết Tài khoản vàng** — biến thể S26: số lượng lớn, "≈ giá trị", quy đổi đơn vị, `price-freshness`, `price-update-banner` (Chủ hộ có "Áp dụng"), Ngày/Tháng/Năm theo số lượng; ⋮ Sửa, Điều chỉnh số dư, Mua vàng, Bán vàng. FR-66, FR-67, FR-68. (EXPERIENCE §Vàng)
UX-DR459: **S25 loại Vàng và S54 Form Loại vàng** — S25 chọn Loại vàng (hoặc "Thêm Loại vàng…"), số lượng ban đầu bằng `quantity-input`, nhóm "Vàng", không trường tiền tệ, không "Chuyển khoản tính như Chi"; S54: tên, đơn vị (khoá sau khi lưu), nguồn giá hoặc "Chỉ nhập tay", giá quy đổi; S23 › Tiền tệ và vàng hai nhóm Tiền tệ phụ, Loại vàng (của Hộ). Loại vàng của Hộ: chỉ Chủ hộ. Quỹ riêng bằng vàng (Vuong xác nhận 08/12): S25 loại Quỹ › Riêng có nhóm "Loại vàng" trong trường tiền tệ (Loại vàng của Hộ, Loại vàng riêng của mình, "Tạo Loại vàng riêng…" mở S54 biến thể "Loại vàng riêng" có chú thích khoá), số dư ban đầu bằng `quantity-input`, không công tắc Quỹ nhận mặc định [ASSUMPTION]; Chủ hộ và Người ghi; Loại vàng riêng không hiện ở S23 [ASSUMPTION]. FR-13, FR-66, FR-67. (EXPERIENCE §Vàng, HV-19)
UX-DR460: **S53 Sheet Cập nhật giá** — hàng: tên, hiện hành → mới, mức đổi bằng chữ không màu, nguồn, giờ, ô chọn; "Áp dụng N giá" + snackbar "Giao dịch cũ không đổi"; công tắc "Tự áp dụng giá thị trường" (mặc định tắt) + ghi công nguồn; chỉ Chủ hộ. FR-11, FR-68. (EXPERIENCE §Vàng)
UX-DR461: **Giá mới và độ tươi** — `price-update-banner` trên S52 và (chỉ Chủ hộ, bỏ qua được) trên S24 (tab Tài khoản, đoạn Tài khoản tiền, dưới hàng tài sản ròng); `price-freshness` mọi chỗ có giá; > 24 giờ `row-tag` "Có thể đã cũ"; > 72 giờ không Áp dụng, không tự áp dụng; chưa có ảnh chụp: không hiện gì; không thông báo đẩy, không chấm đỏ. FR-68. (EXPERIENCE §Vàng) [ASSUMPTION — UX-Q31]
UX-DR462: **S11 với vàng và giá thị trường** — `quantity-input` (hậu tố đơn vị, không phím `000`), "≈ X ₫"; trường "Giá quy đổi" thay "Tỷ giá"; Mua/Bán vàng là Chuyển khoản khác tiền tệ với nhãn "Giá"; chip "Dùng giá thị trường" cho riêng Giao dịch (mọi Vai trò được ghi), cả với Tiền tệ phụ. FR-11, FR-66, FR-67, FR-68. (EXPERIENCE §Vàng, HV-4)
UX-DR463: **gold-account-row, quantity-input, price-freshness, price-update-banner, price-update-sheet** theo DESIGN §Components › Vàng và giá thị trường; Quỹ riêng bằng vàng (chỉ chủ Quỹ thấy) dùng `gold-account-row` kèm `private-fund-badge`; icon `toll` [ASSUMPTION — UX-Q32]; không token màu hay chữ mới, không màu vàng kim/amber. (DESIGN)
UX-DR464: **Quà hiện vật của Khách mời** (Epic 15) — S51 ô "Quà hiện vật" (≤ 200 ký tự, "Chỉ ghi chú, không tính vào Tiền mừng"); `guest-row` icon `redeem` + chữ quà; không vào tổng nào; cột "Quà hiện vật" trong Excel Đám tiệc. FR-64. (EXPERIENCE §Đám tiệc, §Vàng)
UX-DR465: **Vàng mừng ở Đám tiệc** (Epic 16) — S51 "Mừng vàng" (Loại vàng + số lượng) khi Hộ có Loại vàng; dải tóm tắt "Vàng: 5 chỉ SJC miếng"; S49 đối chiếu vàng theo số lượng + "Ghi phần vàng chênh vào sổ" mở S11 Thu trên Tài khoản vàng. FR-64, FR-66. (EXPERIENCE §Vàng)
UX-DR466: **ad-label** (Epic 17; Vuong 11/12/2026, FR-35) — chip "QC" (en "Ad") trên mọi khung quảng cáo app tự vẽ: `label-sm` `on-surface` trên `surface-container-highest`, viền 1px `outline`, bo `rounded.sm`; token sẵn có, **không amber** (amber chỉ cho Pending sync), khác chip amber của mockup `[ASSUMPTION]`; mạng quảng cáo phải nhận chữ "QC", nếu không dùng "Quảng cáo" (DESIGN O-15). (DESIGN Components › Quảng cáo Gói Miễn phí; mockup free-plan-ads)
UX-DR467: **ad-native-card ở Home** (Story 17.2) — một thẻ cao bằng một dòng Giao dịch (tối thiểu 64, lớn lên theo cỡ chữ), nền như khối ngày (`surface-container-lowest`; tối `surface-container`), viền đứt 1px `outline`, bo `rounded.md`, không bóng: icon nhà quảng cáo 40 · `ad-label` + tiêu đề `label-lg` · dòng phụ `body-sm` · nút hành động `button-secondary` · ✕ ("Ẩn quảng cáo", ẩn thẻ native 24 giờ trên máy); link "Bỏ quảng cáo" `body-sm` `primary` dưới thẻ → `/plan`. Ngay dưới "Giao dịch gần đây", trên "Số dư"; expanded: cuối cột trái; chỉ hiện khi đã tải lúc Home dựng, tải muộn không chèn `[ASSUMPTION]`; không số tiền, không icon Danh mục. (EXPERIENCE §Quảng cáo ở Gói Miễn phí ①, UX-Q34)
UX-DR468: **ad-native-card ở Sổ › Ngày** (Story 17.2) — giữa hai khối ngày, sau khối có Giao dịch thứ 8, 16, 24 của Kỳ đang xem, tối đa 3; Kỳ < 8 ngày có Giao dịch → không thẻ `[ASSUMPTION]`; không bao giờ trong khối ngày hay trên `book-toolbar`; không ở kết quả tìm/lọc, chọn nhiều, Lịch, Tuần, Tháng, Tổng kết, Notes `[ASSUMPTION]`; không chọn được, không tính vào tổng. (EXPERIENCE §Quảng cáo ②)
UX-DR469: **ad-banner-slot** (Story 17.3) — banner thích ứng (~50 dp, tối đa 64) cố định ngay trên `bottom-nav`, nền `surface-container-low`, đường mảnh trên `outline-variant`; SDK vẽ quảng cáo, app không vẽ đè; nội dung cuộn có đệm dưới bằng chiều cao banner. Chỉ ở Báo cáo (ba tab), Tài khoản (S24, hai đoạn `[ASSUMPTION]`), Sổ › Tuần, Tháng ("danh sách Kỳ", UX-Q40 `[ASSUMPTION]`). Ẩn, không giữ chỗ khi bàn phím mở, S6 phủ, chọn nhiều, tải lỗi. Expanded: cuối vùng nội dung `[ASSUMPTION]`. (EXPERIENCE §Quảng cáo ③)
UX-DR470: **ad-interstitial sau khi lưu** (Story 17.4) — chỉ sau khi lưu Giao dịch mới từ S11 mở trong app; `snackbar` "Đã lưu" 0,8 giây trên màn trước rồi đôi khi video toàn màn (bỏ qua sau 5 giây, luôn đóng được), về đúng màn đó. Tối đa 1 lần mỗi 4 lần lưu hợp lệ, ≥ 10 phút, ≤ 4 lần/ngày (giờ Việt Nam); chỉ khi video đã tải sẵn. Không bao giờ: 3 ngày đầu của Hộ, "Lưu & tiếp" (UX-Q33), widget và lối tắt ghi nhanh ngoài app, nhập file, sửa/xoá/sao chép/sửa hàng loạt, xác nhận đề xuất AI, offline. (EXPERIENCE §Quảng cáo ④)
UX-DR471: **ad-rewarded-offer** (Story 17.5) — trong Trợ lý AI khi còn ≤ 1 Lượt AI hay đã hết: `button-secondary` icon `smart_display` "Xem video, nhận +5 Lượt AI" + "Còn N lần hôm nay" (tối đa 3); cần mạng; "Đang xác nhận…" tới khi máy chủ xác nhận → "+5 Lượt AI cho Hộ hôm nay"; quá 60 giây → "Chưa nhận được thưởng. Thử lại sau." `[ASSUMPTION]`. (EXPERIENCE §Quảng cáo › Video có thưởng)
UX-DR472: **Quy tắc chung của quảng cáo** (Epic 17) — app mobile (bản web chỉ banner, Story 17.6), Gói Miễn phí, không Thành viên trẻ em, sau S2; màn nhập liệu, S12, form, hub "Hộ và Cài đặt", S1–S9, S35, S26, S27 không bao giờ có quảng cáo; không quảng cáo khi mở app, chuyển tab, rời app; tải lỗi → không chỗ trống, không thông báo; Gói trả phí → mọi quảng cáo và link "Bỏ quảng cáo" biến mất ở lần dựng kế tiếp; trình đọc màn hình đọc "Quảng cáo. <tiêu đề>…", không live region; vùng chạm ✕ và link ≥ 48; cỡ chữ 200% không cắt. (EXPERIENCE §Quảng cáo, §State Patterns)
UX-DR473: **Hàng "Gói" ở S23** (Story 18.1) — `settings-row` chỉ đọc cho mọi Thành viên: "Premium · Quà tặng · đến 11/03/2027" / "trọn đời" / "Mua" / "Mã ưu đãi" / "Miễn phí"; người mua hay người nhận hiện tên Thành viên, không tên người tặng.
UX-DR474: **S55 Gói của bạn** (Story 18.1, 18.6) — Cài đặt › Gói: Gói của Hộ đang mở; "Quà tặng và mã của bạn" (nguồn, hạn, "Đang áp cho Hộ …" / "Chưa áp" / "Đã thu hồi", nút "Áp cho Hộ" mở sheet chọn Hộ); hàng "Nhập mã ưu đãi" (web, Android; không có trên iOS) mở sheet có ô mã chữ in hoa và "Đổi mã"; câu lỗi cố định theo EXPERIENCE; offline nút tắt "Cần mạng".
UX-DR475: **Khung trang quản trị** (Story 18.3, 24.18) — bản web và app Android, chỉ tài khoản có claim `admin`; lối vào "Quản trị" cuối sidebar / cuối S34; ngoài shell của Hộ; thanh trên "Quản trị OurMoney" + chip môi trường (`dev` trung tính, `prod` `error-container`) + "Về app"; điều hướng Tổng quan · Người dùng · Mã ưu đãi · Dấu hiệu gian lận; `page-layout` một cột 1200.
UX-DR476: **Dấu ngày dùng không có giao diện** (Story 18.4) — ghi một lần mỗi ngày khi vào foreground, không chặn, không thông báo; tắt bằng `usage_markers_enabled`.
UX-DR477: **S56 Tổng quan và `admin-stat-tile`** (Story 18.4) — ô số liệu nhãn `label-md`, số `headline-sm` chữ số bằng chiều rộng, nền `surface-container-low`, bo `rounded.md`; lưới 2 / 4 cột; biểu đồ trong `chart-frame` có dạng bảng; dòng "Số liệu đến hết ngày …"; thẻ "Thời lượng sử dụng" chỉ là link GA4 kèm giới hạn đồng ý; trống → `empty-state`.
UX-DR478: **S57, S58 Người dùng** (Story 18.5) — tìm theo email ≥ 3 ký tự; chi tiết không có tên Hộ hay số liệu sổ; mọi hành động qua `confirm-dialog` có ô lý do bắt buộc; nguồn Mua không có Thu hồi mà có link Play Console, RevenueCat; đăng nhập lại khi phiên > 15 phút; nhật ký quản trị ở cuối.
UX-DR479: **S59 Mã ưu đãi** (Story 18.6) — tạo lô (tiền tố, số mã, thời hạn, hạn đổi, số lần dùng, lý do); mã hiện một lần với "Tải CSV" và cảnh báo; chi tiết lô có lần đổi, tắt lô, tắt một mã.
UX-DR480: **S60 Dấu hiệu gian lận** (Story 18.7) — danh sách dấu đang mở bằng câu thường; chạm → S58; "Bỏ qua" / "Đã xử lý" + ghi chú; trống → `empty-state`.
*UX-DR466–UX-DR480 là Epic 17–18 (quảng cáo, Gói, trang quản trị); Calm Layers bắt đầu ở UX-DR481.*
UX-DR481: **Ba tầng Calm Layers** (Epic 19; Vuong chốt 11/12/2026) — nền màn `surface` (sáng `#F2F2F5` · tối `#111214`) → thẻ `surface-container-lowest` (`#FFFFFF` · `#1C1D21`) chứa **mọi** nhóm nội dung, viền 1px `outline-variant`, bóng `level-1` ở chế độ sáng, không bóng ở chế độ tối → ô nhập lõm `surface-container-low` (`#F2F2F5` · `#26282D`) chỉ nằm trong thẻ; không có tầng thứ tư; thẻ tách nền 1.12:1 sáng, 1.11:1 tối. FR-25, NFR-11. (DESIGN Brand & Style, Colors › Bề mặt, Elevation; mockup `mockups/calm-layers.html`)
UX-DR482: **Chủ đề màu chỉ đổi màu nhấn** (Story 19.1) — giữ bộ chọn, 5 chủ đề miễn phí + 6 Premium, mặc định deepBlue, lưu theo Người dùng; chủ đề chỉ đổi `primary`, `on-primary`, `primary-container`, `on-primary-container`, `primary-fixed`, `on-primary-fixed-variant` (nút chính, nền nút tonal, nav đang chọn, công tắc, tiêu điểm, gradient hero); mọi vai trò bề mặt, chữ, đường viền cố định theo frontmatter (`blendLevel` 0 + ghi đè bề mặt); bỏ cách vá tối của Story 4.20; chấm thứ ba của ô xem trước chủ đề thành hero tí hon; mỗi chủ đề: `primary` ≥ 4.5:1 trên `#FFFFFF`, `primary-dark` ≥ 4.5:1 trên `#1C1D21` (đo 11/12: 6.43–6.50 và 9.86–9.93, không chủ đề nào phải bỏ). **Primary sáng = màu seed của chủ đề nhờ `keepPrimary` (Vuong chốt 11/12/2026, DESIGN O-13): deepBlue navy `#223A5E`, trắng trên đó 11.44:1; chủ đề có seed < 4.5:1 trên `#FFFFFF` giữ primary tông 40 của key colours; tối giữ key colours (`#A8C8FF`).** FR-25. (DESIGN Colors › Chủ đề màu)
UX-DR483: **Chữ tương phản cao** (Story 19.1) — chữ chính `on-surface` `#141A24` · `#EEF1F5`; chữ phụ `on-surface-variant` `#3C3C44` · `#C4CCD7`; meta `on-surface-muted` `#5C5C66` · `#A7B0BE`; tiêu đề nhóm `group-title` `#3A3A42` · `#C9D1DC` đậm 700; mọi cặp chữ trung tính và chữ của nút ≥ 5.5:1 trên đúng bề mặt (bảng DESIGN › Độ tương phản, 38 hàng sáng, 39 hàng tối); màu Thu/Chi giữ ngưỡng 4.5. NFR-11. (DESIGN Colors › Chữ, Độ tương phản)
UX-DR484: **Font Inter** (Story 19.1) — Inter cho mọi vai trò, đóng gói trong `assets/fonts/` (400/500/600/700/800, SIL OFL 1.1), không tải mạng; thay Plus Jakarta Sans; chữ số bằng chiều rộng cho mọi số tiền; thang mới: body 15, meta 12.5/500, tiêu đề hàng và nút 15/600, tiêu đề nhóm `group-title` 13/700 (token mới, 14 token), số chính `currency-display` 34/800 −0.02em, số khác `currency-body` 15/700; kiểm dấu tiếng Việt ở 100% và 200%. NFR-11. (DESIGN Typography)
UX-DR485: **Bo góc và bóng Calm Layers** (Story 19.1) — `rounded` sm 4 · DEFAULT 10 · md 14 (ô nhập, nút) · lg 18 (thẻ) · xl 22 (hero, hộp thoại, sheet) · full; bóng trung tính không pha màu chủ đề: `level-1` thẻ, `level-1-row` núm và phím, `level-2` nút chính, `level-hero`; chế độ tối không bóng ở tầng nghỉ. (DESIGN Elevation, Shapes)
UX-DR486: **grouped-list** (Story 19.2) — tiêu đề nhóm nhỏ đậm `group-title` ngoài thẻ; các hàng trong một thẻ trắng `rounded.lg`, cách nhau bằng đường mảnh `outline-variant` thụt tới chữ; hành động của nhóm là nút tonal trong thẻ; ghi chú dưới thẻ `body-sm` `on-surface-muted`; tiêu đề nhóm là heading cho trình đọc màn hình. (DESIGN `grouped-list`; EXPERIENCE Component Patterns)
UX-DR487: **button-tonal, bỏ nút chỉ có viền** (Story 19.2) — nút phụ nền `primary` 10% trên thẻ (tối `primary-container`), chữ `primary` (tối `on-primary-container`), không viền, không bóng, bo 14, cao ≥ 48; thay mọi `OutlinedButton` / `button-secondary`; nút chính đặc có bóng `level-2`, tắt = cùng nút mờ 40% (không nền xám); chữ nút tonal ≥ 5.5:1 ở cả 11 chủ đề (đo 11/12: 5.54–5.62 sáng, 7.20–7.31 tối). (DESIGN `button-primary`, `button-tonal`)
UX-DR488: **Nút nguy hiểm và Vùng nguy hiểm** (Story 19.2, 19.3) — `button-danger-tonal` nền `danger-tonal` `#FCE8EC`, chữ `on-danger-tonal` `#AD2045` (5.83:1; tối `#3A1C25` / `#FDA4AF` 8.09:1); hành động phá huỷ ở nhóm `danger-zone` "Vùng nguy hiểm" cuối màn (S21 Rời Hộ, Xoá Hộ; S34 Xoá tài khoản `[ASSUMPTION]`; chi tiết Tài khoản tiền), không bao giờ sát nút chính; hộp thoại xác nhận không đổi. FR-6, FR-31. (DESIGN `button-danger-tonal`, `danger-zone`; EXPERIENCE HV-21)
UX-DR489: **Ô nhập lõm** (Story 19.2) — `text-field`, `date-time-field`, `amount-input`: nền `surface-container-low`, không viền, bo 14; nhãn luôn hiện trong ô (`body-sm` `on-surface-muted` khi có giá trị); tiêu điểm: nền trắng + viền 1.5px `primary` + quầng 4px `primary` 10%; lỗi: viền 1.5px `error` + `field-error`; giới hạn ô / thẻ 1.12:1 đã ghi (DESIGN O-14). (DESIGN `text-field`)
UX-DR490: **Một kiểu bộ chọn chế độ** (Story 19.2) — `segmented-control` rãnh xám `surface-container-high` (tối `surface-container-low`), núm trắng nổi (tối `surface-container-highest`), nhãn đang chọn 700 `on-surface`, đoạn khác 600 `on-surface-variant`; dùng cho S11 Chi/Thu/Chuyển khoản (nhãn đang chọn theo màu loại), Sổ Ngày/Lịch/Tuần/Tháng/Tổng kết/Notes, Tài khoản tiền/Quỹ, S16, Ngày/Tháng/Năm, Chi/Thu ở S30 (bỏ chip cam); ←/→ đổi đoạn; cuộn ngang khi không đủ chỗ; tab gạch chân chỉ cho Báo cáo · Xu hướng · Ngân sách. (DESIGN `segmented-control`; EXPERIENCE Component Patterns)
UX-DR491: **hero-card** (Story 19.2) — một cái mỗi màn, cho con số chính: gradient tròn từ `on-primary-fixed-variant` của chủ đề (sáng 12% ở góc trên cuối, gốc ở 45%, tối 35% ở cuối; bảng màu sáng ở cả hai chế độ), viền 1px champagne `hero-accent` 45%, bo 22, bóng `level-hero` (tối không); chữ trắng (eyebrow 80%), số 34/800 có dấu, chip trắng 10%, thanh tiến độ champagne trang trí; chữ trắng ≥ 5.5:1 trên gốc ở mọi chủ đề; giảm độ trong suốt → nền đặc. (DESIGN `hero-card`)
UX-DR492: **S12 Chi tiết Giao dịch** (Story 19.4) — đầu màn `hero-card` (ô icon Danh mục, "Chi · Ăn uống", số tiền, ngày giờ); nhóm "Thông tin" (Tài khoản tiền, Quỹ, Ghi chú, Tag, Người tạo…) và "Lịch sử sửa" là `grouped-list`; Sao chép giữ trên thanh trên; Sửa và Xoá xuống `bottom-action-bar` (Xoá `button-danger-tonal` đầu, "Sửa Giao dịch" `button-primary` cuối) trên bottom-nav; cùng quyền, cùng luồng, nhãn đọc như Story 4.17. FR-14, FR-15. (DESIGN `bottom-action-bar`; EXPERIENCE S12)
UX-DR493: **Cài đặt, hub và màn con theo nhóm thẻ** (Story 19.3) — S34, S20, S21, S22, S23, S30–S35, S41 và màn Ngân sách dùng `grouped-list`; tiêu đề nhóm `group-title` (không còn màu `primary`); hàng `label-lg` 15/600 + giá trị `body-md` 500; nút có viền thành nút tonal; Cài đặt Hộ nhóm Kỳ và tuần · Ghi sổ · Tiền tệ. FR-11, FR-12, FR-25. (EXPERIENCE §Danh mục bề mặt › S34; mockup calm-layers A, H, web)
UX-DR494: **Home, Sổ và Form ghi theo Calm Layers** (Story 19.4) — Period card thành `hero-card`; ô Ghi nhanh là thẻ trắng (Chi giữ phủ màu Chi); "Giao dịch gần đây", khối ngày, `summary-strip` là thẻ trắng; tiêu đề phần là `group-title`; S11 ô lõm, `segmented-control` loại, phím số trắng nổi, phím phép tính tonal. FR-16, FR-25. (mockup calm-layers C, D, E)
UX-DR495: **Báo cáo, Tài khoản và web theo Calm Layers** (Story 19.5) — Báo cáo: tab gạch chân cấp trang, khung biểu đồ và danh sách Danh mục là thẻ; S24: `hero-card` tài sản ròng (chạm mở biểu đồ như hàng tóm tắt cũ), mỗi nhóm Tài khoản tiền là một `grouped-list` có tổng ở tiêu đề; expanded: sidebar là thẻ trắng, nội dung trong cột 680 (màn một cột) / 1200, bảng Sổ và `record-form-panel` theo token mới; widget S38 nút phụ tonal. FR-10, FR-24. (mockup calm-layers F, G, web)
UX-DR496: **Rà chế độ tối và 200%** (Story 19.5) — mọi màn đã đổi ở 19.3–19.5 có golden tối và golden 200%; tối tách tầng bằng tông, không bóng; `contrast_test` qua cho cả 11 chủ đề; mọi chuỗi kiểm dấu tiếng Việt không bị cắt với Inter. NFR-11. (DESIGN Elevation, Typography)
*UX-DR497–UX-DR502 (Epic 15) đánh số lại 11/12/2026 từ UX-DR450–UX-DR455, vì main đã dùng các số đó cho Story 4.20, 4.21.*
UX-DR497: **S48 Đám tiệc** — ⚙ › Đám tiệc (hub "Hộ và Cài đặt", giữa Cài đặt Hộ và Danh mục; expanded: mục sidebar "Hộ và Cài đặt" › Đám tiệc; Story 4.19): nhóm Sắp tới / Đã qua – Đã xong, `event-card`, "Tạo Đám tiệc" (Chủ hộ, Người ghi), Tra cứu Khách mời, ⋮ Tải file mẫu, Đám tiệc đã xoá; trống có `empty-state`. FR-62, FR-64. (EXPERIENCE §Đám tiệc)
UX-DR498: **S49 Chi tiết Đám tiệc** — màn con của hub (toàn màn, quay lại, không bottom-nav như mọi màn con của hub; Story 4.19); `primary-tabs` Tổng quan · Chi phí · Khách mời; Tổng quan có `event-summary`, dải đối chiếu Tiền mừng + "Ghi phần chênh vào sổ", ba `chart-frame`; Chi phí là khối ngày `day-group` + `transaction-row` như Sổ (UX-DR430) + khoản dự kiến "Ghi vào sổ"; Khách mời có tóm tắt, tìm, lọc, sắp xếp, `guest-row` ảo hoá; expanded hai cột, Khách mời dạng bảng. FR-62…FR-65. (EXPERIENCE §Đám tiệc)
UX-DR499: **S50 Form Đám tiệc** — loại (chip + "Loại khác…"), tên, ngày (+ ngày kết thúc), địa điểm, dịch vụ, Ngân sách, khoản dự kiến, ghi chú; "Đánh dấu đã xong"/"Mở lại", "Xoá Đám tiệc" với `confirm-dialog` nêu số Giao dịch ở lại Sổ. FR-62. (EXPERIENCE §Đám tiệc)
UX-DR500: **S51 Form Khách mời và Thêm nhanh** — họ tên gợi ý từ Đám tiệc trước, quan hệ chip theo loại Đám tiệc, Tiền mừng, đi cùng (− +), Có đến, hình thức nhận, ghi chú; "Lưu và thêm tiếp" giữ sheet, giữ quan hệ, đọc "Đã thêm <tên>"; trùng tên chỉ cảnh báo. FR-64. (EXPERIENCE §Đám tiệc)
UX-DR501: **Nhập/xuất Excel Đám tiệc** — cùng bố cục, trạng thái, lỗi của S35; xem trước hai phần Khách mời và Chi phí; cần mạng; hoàn tác; xuất `<tên>.xlsx` (Tổng kết, Khách mời, Chi phí) chạy offline, mọi Vai trò. FR-65. (EXPERIENCE §Đám tiệc)
UX-DR502: **Đám tiệc trong S11, Sổ, Báo cáo** — `input-chip` "Đám tiệc" cạnh Tag, Ảnh (chỉ Thu, Chi); `event-chip` trên dòng Sổ, S12, S14 là thứ duy nhất thêm vào dòng (dòng gọn như Giao dịch thường); trường lọc Đám tiệc sau Tag trong sheet / popover Bộ lọc (UX-DR432, UX-DR433; chip chỉ hiện khi đang lọc); bộ lọc S16 Tất cả / một Đám tiệc / Không tính Đám tiệc với chú thích phạm vi. FR-63. (EXPERIENCE §Đám tiệc, §Component Patterns)
*UX-DR466–UX-DR480 giữ cho PR đang mở; Epic 20 (13/12/2026) bắt đầu ở UX-DR503.*
UX-DR503: **Nút "Sửa Danh mục" trong bảng chọn Danh mục** (Story 20.1; Vuong chốt 13/12/2026) — `picker-sheet` biến thể Danh mục ở S11 (Danh mục, Danh mục phí), S31 Form Mẫu, S32 Form Định kỳ: nút icon `edit` ngay trước "Đóng" trên hàng tiêu đề, vùng chạm 48, tooltip và nhãn đọc "Sửa Danh mục"; chỉ Chủ hộ (quyền quản lý Danh mục, như `canManage` của S30), Vai trò khác không có nút (ẩn, không mờ); có ở mọi trạng thái của sheet (lưới, danh sách cỡ chữ lớn, tìm, Danh mục con, trống); không có ở Bộ lọc Sổ; không có ở bảng chọn Danh mục của sửa hàng loạt, Ngân sách, S50, sửa đề xuất AI `[ASSUMPTION]`; theo Money Manager Android 4.13.3 (biểu tượng bút chì mở cài đặt Danh mục). FR-12, FR-5. (EXPERIENCE §S11 Form Giao dịch)
UX-DR504: **Từ bảng chọn sang S30 rồi quay lại** (Story 20.1) — chạm "Sửa Danh mục": sheet đóng, S30 được đẩy lên trên form (compact/medium: màn con của hub; expanded: đẩy route như "Mở Danh mục", `record-form-panel` còn bên dưới `[ASSUMPTION]`), mở sẵn đoạn Chi/Thu theo loại của bảng chọn (Danh mục phí → Chi); form giữ mọi trường; quay lại → bảng chọn cùng loại tự mở lại với danh sách mới; đúng một Danh mục mới của loại đó được tạo trong lúc ở S30 → form chọn sẵn nó `[ASSUMPTION — Claude đề xuất]`, không thì không tự chọn. FR-12. (EXPERIENCE §S11 Form Giao dịch)
UX-DR505: **URL máy chủ MCP và nhóm "Kết nối từ claude.ai" ở S41** (Story 20.2; Vuong chốt URL 12/12/2026) — mọi chỗ S41 hiện địa chỉ máy chủ dùng `https://mcp-<số dự án>.asia-southeast1.run.app` của môi trường đang chạy (không dùng `cloudfunctions.net`: OAuth của claude.ai trả 404 ở đó); nhóm `grouped-list` "Kết nối từ claude.ai" khi Hộ đã bật kết nối AI: hàng địa chỉ (chữ chọn được) + nút tonal "Sao chép", ghi chú các bước trên claude.ai web (Customize › Connectors › Add custom connector), app Claude trên điện thoại dùng connector đã thêm trên web, tài khoản tổ chức có thể bị tắt connector tự thêm `[ASSUMPTION: vị trí, câu chữ, điều kiện hiện của nhóm]`. FR-58. (EXPERIENCE §Kết nối AI)
UX-DR506: **Danh sách dài dựng lười, cập nhật đúng chỗ** (Story 20.3, 20.4; Vuong yêu cầu 12/12/2026) — Sổ, kết quả tìm/lọc, Home, S24, S26, S33, S30, bảng chọn Danh mục / Tài khoản tiền / icon, Báo cáo, S31, S32, Ngân sách, S14: chỉ dựng phần trong tầm nhìn; một thay đổi chỉ dựng lại phần hiển thị nó; ô tìm của bộ chọn icon lọc sau khi ngừng gõ 200 ms `[ASSUMPTION]`; người dùng không thấy gì khác (thứ tự, nội dung, tiêu điểm, nhãn đọc, chạm, phím tắt giữ nguyên). NFR-5, NFR-11. (EXPERIENCE §Responsive & Platform › Hiệu năng)
UX-DR507: **Giữ hiệu ứng mờ và giữ nguyên giao diện khi tối ưu** (Epic 20; Vuong chốt 12/12/2026) — thanh trên, thanh dưới và `bottom-action-bar` giữ nền mờ (`BackdropFilter`) đúng như hiện nay; tối ưu hiệu năng không thiết kế lại, không đổi token DESIGN.md, bố cục hay golden. (EXPERIENCE §Responsive & Platform › Hiệu năng)
*UX-DR503–UX-DR509 để dành cho Epic 20 và các PR đang mở; Ăn uống (Epic 21–23, Sprint Change Proposal 13/12/2026) bắt đầu ở UX-DR510.*
UX-DR510: **Lối vào Ăn uống** — mục "Ăn uống" (icon `restaurant`) trong hub "Hộ và Cài đặt" ngay sau Đám tiệc; expanded qua mục sidebar "Hộ và Cài đặt"; chỉ hiện khi Hộ bật module, riêng Chủ hộ luôn thấy (mở S70 để bật); route `/household/meals…`; màn con của hub, không bottom-nav, không ô thứ sáu `[ASSUMPTION — UX-Q36]`. FR-72. (EXPERIENCE §Ăn uống › Lối vào)
UX-DR511: **Khung module Ăn uống** — thanh trên quay lại + "Ăn uống" + ⋮ (Thực phẩm · Nhập từ Excel · Cài đặt Ăn uống; Người xem chỉ Thực phẩm và Cài đặt chỉ đọc); `primary-tabs` **Hôm nay · Đi chợ · Cá nhân** `[ASSUMPTION — UX-Q37]`, tab nhớ trong phiên; trạng thái trống "Bắt đầu với Ăn uống" (Nhập từ Excel · Thêm người). FR-72. (EXPERIENCE §Ăn uống › Khung module)
UX-DR512: **Bộ chọn ngày và người** — nút ‹ › quanh "Hôm nay, T7 13/12", chạm mở lịch; `segmented-control` Cả nhà · từng người (quá 4: chip cuộn); ngày và người giữ khi đổi tab. FR-75. (EXPERIENCE §Ăn uống › S61)
UX-DR513: **`meal-item-row`** — icon trạng thái chạm được (vòng chưa → đã ăn → không ăn → chưa, vùng chạm 48), tên ngắn + (cách nấu), lượng, kcal; Không ăn chữ gạch; Phát sinh `row-tag`; Cả nhà gộp món giống nhau một dòng có phần từng người; `pending-pill` khi chờ đồng bộ. FR-75. (DESIGN meal-item-row)
UX-DR514: **`intake-card` và `intake-status-tag`** — mỗi người: "1.250 / 1.600 kcal", `budget-bar`, protein, dòng tuần; trạng thái Đạt mục tiêu · Vượt mục tiêu · Vượt TDEE · Quá ít · Chưa có dữ liệu luôn icon + chữ; ngày tương lai ghi "Kế hoạch". FR-75. (DESIGN intake-card, intake-status-tag)
UX-DR515: **S62 Sheet món** — `segmented-control` Chưa đánh dấu · Đã ăn · Không ăn (phát sinh: chỉ Đã ăn), lượng − / + (bước 0,5; g bước 10) kèm "≈ 150 g · 248 kcal · 46 g protein", Đổi món, Cách nấu, Ghi chú, Xoá món (Hoàn tác 5 giây); lưu khi đóng `[ASSUMPTION]`; offline. FR-75. (EXPERIENCE §Ăn uống › S62)
UX-DR516: **S63 Thêm món** — Phát sinh hôm nay · Lên thực đơn; nhiều người cùng lúc; bộ chọn Thực phẩm (tìm, ⭐ trước, nhóm, "Thực phẩm mới"); "Chép từ ngày khác" `[ASSUMPTION]`. FR-75. (EXPERIENCE §Ăn uống › S63)
UX-DR517: **S64 Thực phẩm** — `food-row` theo nhóm trong `grouped-list`, tìm, `filter-chip` nhóm và ⭐, form (đơn vị gợi ý + gõ, gram ẩn khi g, dinh dưỡng /100 g, nhóm, khẩu phần, ⭐, Cách mua, ghi chú, "Khẩu phần: 261 kcal"), Thực phẩm đã xoá; expanded là bảng. FR-74. (EXPERIENCE §Ăn uống › S64)
UX-DR518: **S66 Form Hồ sơ** — nhóm Người · Cơ thể · Kế hoạch; xem trước ★ và Đánh giá khi gõ; ô đồng ý bắt buộc khi tạo (chữ theo chính mình / người khác / trẻ em), cần mạng; "Bắt đầu chặng mới"; `danger-zone` Xoá hồ sơ / Xoá hẳn (gõ tên); thông báo một lần cho Thành viên được gắn hồ sơ do người khác lập. FR-73, FR-72, CR-12. (EXPERIENCE §Ăn uống › S66)
UX-DR519: **S65 Cá nhân › Mục tiêu** — ★ mục tiêu ngày lớn, tuần, TDEE, BMR, BMI + nhãn, macro, thâm hụt, tốc độ, ngày dự kiến, số tuần, số tuần tối thiểu, Đánh giá (icon + câu), chú thích y tế. FR-73. (EXPERIENCE §Ăn uống › S65)
UX-DR520: **`weight-chart` và nhật ký cân** — điểm thực tế `primary`, đường kế hoạch liền và mục tiêu đứt cùng `chart-line`, "Xem dạng bảng"; "Ghi cân nặng" (sheet), danh sách lần cân với "KH x kg · đúng hoặc đi trước / chậm hơn" `[ASSUMPTION]`; `CustomPainter` trong `RepaintBoundary`. FR-77. (DESIGN weight-chart)
UX-DR521: **Thâm hụt và `nutrition-week-table`** — luỹ kế đạt / cần, ước giảm, cột thâm hụt theo tuần trong `chart-frame`; bảng 7 tuần: thẻ gập trên compact, bảng cột đầu ghim từ medium, hàng "Cả kế hoạch", ‹ › đổi 7 tuần. FR-77. (DESIGN nutrition-week-table)
UX-DR522: **S67 Đi chợ** — `filter-chip` khoảng (sáu lựa chọn) + dòng khoảng cụ thể, đổi ngày gốc; Theo nhóm · Theo bữa; `shopping-row` có `checkbox` Đã mua, tổng lượng, phần từng người; "Đã mua 5/12"; mục Mua sẵn / ăn ngoài không ô `[ASSUMPTION — UX-Q39]`; ⋮ "Bỏ hết dấu đã mua"; Người xem, Người ghi tạm khoá ô tắt kèm "Chỉ xem" `[ASSUMPTION]`. FR-76. (EXPERIENCE §Ăn uống › S67)
UX-DR523: **Gửi danh sách** — chữ thuần (tiêu đề khoảng, nhóm, ☐/☑, mục Mua sẵn, "— Gửi từ OurMoney") `[ASSUMPTION]`; Android bảng chia sẻ hệ thống; web Web Share API, không có thì chép + snackbar "Đã chép danh sách — dán vào Zalo"; offline. FR-76. (EXPERIENCE §Ăn uống › S67)
UX-DR524: **S69 Nhập Excel Ăn uống** — bố cục, trạng thái, lỗi của S35; chọn file → ghép người (hồ sơ có sẵn · mới gắn Thành viên · mới không gắn ai · bỏ qua) + đồng ý → xem trước (Thực phẩm mới/đã có/khác số liệu với lựa chọn Giữ / Cập nhật, món mới/đã có theo người, lần cân, lỗi theo sheet/hàng) → nhập → Hoàn tác; cần mạng. FR-78. (EXPERIENCE §Ăn uống › S69)
UX-DR525: **S70 Cài đặt Ăn uống và màn đồng ý** — công tắc "Bật Ăn uống cho Hộ" (Chủ hộ) mở màn "Dữ liệu sức khoẻ của gia đình" (Đồng ý và bật · Để sau; cần mạng); "Cho AI đọc và đề xuất thực đơn"; danh sách hồ sơ; Lần nhập; Hồ sơ đã xoá; người khác chỉ đọc. FR-72, FR-79, CR-12. (EXPERIENCE §Ăn uống › S70)
UX-DR526: **S68 Thực đơn đề xuất từ AI** — `meal-plan-preview` mỗi ngày (tổng / ★, protein / mục tiêu, `intake-status-tag`, món "Sẽ thay"), ghi chú AI, Áp dụng · Bỏ; Thực phẩm/hồ sơ không còn → chỉ Bỏ; thẻ ở S42 và dải ở S61. FR-79. (EXPERIENCE §Ăn uống › S68)
UX-DR527: **Trạng thái Ăn uống** — trống (module, ngày, bữa, khoảng đi chợ, hồ sơ), "Cần mạng" (bật, lập hồ sơ, nhập, xoá hẳn), chờ đồng bộ (`pending-pill`), quyền (nút ghi ẩn; Người xem, Người ghi tạm khoá tự ghi trạng thái, lượng, món phát sinh và cân của hồ sơ gắn với mình — Q-NUT-2, Vuong chốt 13/12/2026; icon món người khác tắt kèm "Chỉ sửa được món của bạn"; ô Đã mua tắt kèm "Chỉ xem" `[ASSUMPTION]`), Thực phẩm "(đã xoá)". FR-72, FR-75. (EXPERIENCE §Ăn uống › Quyền, Offline)
UX-DR528: **Định dạng số và tiếp cận** — "1.250 kcal", "96 g", "68,4 kg" (vi; en ngược dấu), lượng "½" khi không phải g, ngày "T7 13/12"; formatter tạo một lần; mọi icon trạng thái có nhãn semantics ("Đã ăn", "Không ăn"); biểu đồ có "Xem dạng bảng"; 320 px chữ 200% không tràn. NFR-11. (EXPERIENCE §Ăn uống › Định dạng số, Cỡ màn)
UX-DR529: **An toàn và riêng tư** — "Công cụ ước tính, không thay thế tư vấn y tế." ở mọi màn có mục tiêu hoặc đánh giá; không dữ liệu Ăn uống trong Analytics, log, báo lỗi; không thông báo đẩy ở P1. FR-72, FR-73, CR-12. (EXPERIENCE §Ăn uống › Riêng tư và an toàn)
UX-DR530: **`meals-today-card` trên Home** — khi module bật và có hồ sơ: ngay sau Period card `[ASSUMPTION — UX-Q38]`, bữa kế tiếp theo giờ (10:00 / 14:00 / 17:00) và món, mỗi người "1.250 / 1.600 kcal" + `intake-status-tag`; chạm mở S61; responsive: compact và medium (Galaxy Fold) một cột, expanded ở cột của Home hai cột. FR-72, FR-75. (DESIGN meals-today-card)

##### Câu hỏi mở / giả định ảnh hưởng P1

Quy tắc mặc định của Sổ giả định: mọi `[ASSUMPTION]` không có dòng riêng → owner **Vương**, xem lại "khi làm màn đó", không chặn kiến trúc hay epics. Dưới đây là các mục developer P1 sẽ gặp.

**Chặn kiến trúc**
- **UX-Q19(a)** — Bật cây semantics Flutter web ngay khi khởi động (ảnh hưởng renderer / hiệu năng). Owner: Vương / kiến trúc. Xem lại: trước kiến trúc. **Chặn KT: Có.** (Phần "Cỡ chữ trong app" đã chốt.)

**Ghi chú cho kiến trúc (xem lại trước kiến trúc, không chặn)**
- Bản nháp S11 giữ qua khoá app / tải lại web / Android dừng app (kho nháp cục bộ). Owner: Vương.
- Báo "bản sửa của bạn không được giữ" — máy phải biết bản sửa của mình bị thay. Owner: Vương.
- Chuyển khoản offline vào "Quỹ riêng của <tên>": máy chủ xác định Quỹ nhận mặc định khi đồng bộ; người khác chỉ biết định danh mức Thành viên. Owner: Vương (quyết định đã có, kiến trúc thực hiện).
- Bị xoá khỏi Hộ: xuất thay đổi chưa đồng bộ ra file hoặc Bỏ. Owner: Vương.
- Nhập file là một lần ghi trọn vẹn; xuất file từ dữ liệu trên máy (chạy offline). Owner: Vương.
- Giới hạn số tiền tối đa; số ảnh / dung lượng ảnh. Owner: Vương.
- **UX-Q22** — Xác minh email: bắt buộc hay gửi nhưng không chặn (tạm). Owner: Vương (PM).

**Xem lại trước epics (không chặn)**
- **UX-Q9** — Trả góp khi đổi Tài khoản tiền của khoản Chi gốc khỏi thẻ (sửa đơn / hàng loạt): chặn, hay huỷ kế hoạch kèm cảnh báo. Owner: Vương (PM).
- **UX-Q10** — Widget: kiểu thứ ba của MM 4.13.3 có vào P1 không; chạm Mẫu trên widget có lưu thẳng không ("ghi bằng một chạm" FR-22); kích thước. Kiểm tra trên máy đang dùng MM. Owner: Vương.
- **UX-Q12** — Làm tròn phép chia ra số lẻ ở VND (tạm: làm tròn + cảnh báo "đã làm tròn"). Owner: Vương.
- **UX-Q14** — Chuyển khoản tính như Chi trên thẻ theo Tài khoản tiền S14 (tạm đếm ở Chi). Owner: Vương.
- **UX-Q18** — Carry-over trên Period card Home và widget tổng (tạm không gồm). Owner: Vương (PM).
- **UX-Q20** — "Số phần đã trả" khi gắn Trả góp: FR-30 nói nhập tay, FR-53 nói tính từ chu kỳ đã chốt (tạm tính sẵn, không sửa tay); nhãn "đã trả x/n" so với "đã đến hạn x/n". Owner: Vương (PM).
- **UX-Q21** — Mẫu / Giao dịch định kỳ có Đích là Quỹ riêng của người khác (tạm chặn). Owner: Vương (PM).
- **UX-Q23** — Quỹ nhận mặc định bị lưu trữ / xoá (tạm buộc chọn mới; hết Quỹ riêng → biến khỏi bộ chọn). Owner: Vương.
- Số dư và tổng gồm thay đổi chờ đồng bộ. Owner: Vương.
- Nút ẩn (không mờ) với Người xem; Người ghi xem Cài đặt Hộ chỉ đọc. Owner: Vương.
- Phạm vi công tắc loại Giao dịch điều chỉnh (tóm tắt, breakdown, Xu hướng, thực chi Ngân sách; theo phiên). Owner: Vương.
- Danh sách thời gian hỏi lại khoá app; độ dài PIN 4–6. Owner: Vương.
- N = 24 giờ cho cảnh báo chưa đồng bộ lâu trên Safari iPhone. Owner: Vương.

**Xem lại khi làm màn đó (không chặn)**
- Mock S11 ở 200% chữ chưa vẽ — phải có trước story S11. Owner: Vương.
- Gán màu biểu đồ cho Danh mục thứ 9+ / do Người dùng tạo, gồm "Phí" và dòng Tính như Chi (story Báo cáo). Owner: Vương.
- Màu gờ Ghi chú theo ngày (sáu màu `accentPalette`, mặc định `outline`) — S15. Owner: Vương.
- Tab Xu hướng cửa sổ 6 Kỳ; tab Báo cáo nhớ trong phiên; đổi tab giữ khoảng — story Báo cáo. Owner: Vương.
- Menu ⋮ Sổ mobile chỉ "Chọn" và "Xuất" — story Sổ. Owner: Vương.
- Nhãn "Vừa thêm" trên S14 mất khi rời Book hoặc tải lại — story S14. Owner: Vương.
- Hình thị giác `primary-tabs` chưa có mock — story Báo cáo. Owner: Vương.
- **UX-Q5** (nhãn bottom-nav tiếng Việt; nhãn tiếng Anh "Remaining", "Adjustment"), **UX-Q7** (xem lại danh sách khai lại sau khi rời màn kết thúc S35), **UX-Q8** (xuất từ Sổ đang lọc: theo bộ lọc hay chỉ khoảng), **UX-Q13** (Số dư cuối thẻ S14 có ghi chú gồm thay đổi chờ đồng bộ không), **UX-Q24** (hiển thị Thu âm, kiểm tra MM), **UX-Q27** (`primary-container` trùng `primary`). Owner: Vương.
- Chế độ tối / màu inverse; `primary-fixed-dark` chói trên nền tối — màn tối đầu tiên. Owner: Vương.
- **UX-Q28** — Biểu đồ Báo cáo có theo màu icon Danh mục không (tạm giữ `chart-*`; DESIGN O-11). Owner: Vương. Xem lại sau Story 4.21.
- **UX-Q36…UX-Q39 (Ăn uống, 13/12/2026)** — lối vào hub + thẻ Home thay vì ô thanh dưới (UX-Q36); `primary-tabs` trong module (UX-Q37); vị trí thẻ Home và giờ đổi bữa (UX-Q38); mục Mua sẵn / ăn ngoài ở Đi chợ (UX-Q39, = PRD Q-NUT-3). Owner: Vương. Xem lại khi làm Epic 21–22; không chặn.
- Các thẻ khác ở chế độ tối (Period card, `account-card`, `template-chip`, `summary-strip`) chưa đổi nền như khối ngày (DESIGN O-12). Owner: Vương. Xem lại sau Story 4.20.
- **UX-Q33, UX-Q34, UX-Q40, DESIGN O-15** (Epic 17, quảng cáo P3) — "danh sách Kỳ" = Sổ › Tuần, Tháng; nút "Lưu & tiếp" chưa có; thẻ native ở Home đẩy "Số dư" xuống; nhãn "QC" trung tính và chính sách AdMob. Owner: Vương. Xem lại trước Story 17.2.
- **UX-Q35, PRD Q-ADM-3** (Epic 18) — trang quản trị ở bản web và app Android (Story 24.18); giữ dấu 13 tháng. Owner: Vương. (Q-ADM-1 và Q-ADM-2 đã quyết Vuong chốt 11/12/2026: dấu ngày dùng là xử lý cốt lõi; quà tặng và mã đi theo người nhận.)
- Bộ cặp màu Thu/Chi tự chọn — S34. Owner: Vương.
- Ngưỡng cỡ chữ 130% / 175% cho Lịch và nhãn Lưu. Owner: Vương.
- Các `[ASSUMPTION]` hành vi nhỏ khác áp quy tắc mặc định (ví dụ: fab-record chọn Tài khoản tiền dùng gần nhất; snackbar 4 giây; tiêu điểm đầu ở Huỷ; tối thiểu 8 ký tự mật khẩu; S7 chặn cả xem; Nhập chỉ Chủ hộ thấy; tối đa 4 Mẫu trên widget; Chủ hộ cũ thành Người ghi sau chuyển quyền). Owner: Vương, khi làm màn đó.

### P1 Scope và thứ tự build

**§9.1 P1 — Bản cho gia đình (nguyên văn nội dung):**
- Nền tảng: Android + web (PWA). Người lớn dùng iPhone ghi sổ qua bản web trên trình duyệt điện thoại trong P1–P2, mọi tính năng ngang bằng trừ widget; nhắc ghi sổ chỉ mức cố gắng (FR-21, FR-56). App iOS từ P3 (hoãn phí Apple 99 USD/năm).
- Tính năng: FR-1…FR-17, FR-19, FR-20, FR-21 (gồm ghi nhanh trên trình duyệt điện thoại), FR-22 (Android), FR-23…FR-26, FR-30, FR-31, FR-36, FR-43…FR-45 (khung đa ngôn ngữ đủ từ đầu; tiếng Việt hoàn chỉnh, tiếng Anh có thể chưa đủ) [ASSUMPTION: khung đa ngôn ngữ từ P1], FR-50…FR-57; CR-1, CR-2 (bản tối thiểu), CR-3, CR-10. Chưa áp giới hạn Gói, chưa có quảng cáo. [ASSUMPTION: không áp giới hạn Gói ở P1]
- Ngang bằng Money Manager: thẻ tín dụng, thẻ ghi nợ, Trả góp, tiết kiệm/đầu tư/bảo hiểm/khoản vay/thấu chi/bất động sản và Chuyển khoản tính như Chi, nhóm và Tính vào tổng, phí chuyển khoản, số tiền âm, sao chép và sửa hàng loạt, các cách xem sổ, Ghi chú theo ngày, Carry-over, xu hướng nhiều khoảng, Ngân sách, ảnh hoá đơn, đa tiền tệ (kể cả Chuyển khoản khác tiền tệ), nhắc ghi sổ, nhập/xuất Excel, widget Android. Thêm các tính năng nhỏ: màu Thu/Chi, màn mở đầu, độ trong suốt widget, đặt lại gợi ý ghi chú. Danh sách này là danh sách kiểm tra trước phát hành (§11).
- Phát hành một lần khi đủ phạm vi (ngoại lệ có chủ đích với nguyên tắc 1, §1.1; rủi ro ra chậm đã chấp nhận).
- Quỹ là Tài khoản tiền loại Quỹ ngay từ P1; mô hình Quỹ cũ (nhãn trên Giao dịch) không dùng.
- Điều kiện lên Google Play: xoá tài khoản trong app và qua link web (FR-31, CR-10) chạy được trước lần phát hành đầu qua Google Play, kể cả kênh thử nghiệm. P1 phát hành qua kênh thử nghiệm Google Play → chính sách bảo mật tối thiểu (CR-2) phải có từ P1.
- Cổng sang P2: SM-1 đạt (cả hai người lớn chỉ ghi OurMoney 4 tuần liên tục, không mở MM; Số dư và dư nợ thẻ khớp ngân hàng cuối Kỳ).

**FR theo giai đoạn:**
- P1 (39): FR-1…FR-17, FR-19…FR-26, FR-30, FR-31, FR-36, FR-43, FR-44, FR-45, FR-50…FR-57 (FR-22 chỉ Android). Thêm sau: FR-58…FR-60 (06/12/2026), FR-61 (08/12/2026), FR-62…FR-65 (Epic 15, Đám tiệc, 08/12/2026) [ASSUMPTION: Đám tiệc thuộc P1], FR-66…FR-68 (Epic 16, vàng và giá thị trường, 08/12/2026) [ASSUMPTION: thuộc P1], FR-72…FR-79 (Epic 21–23, Ăn uống, 13/12/2026; Vuong quyết định thuộc P1, chạy ngay sau Epic 16, trước Story 9.5 và Epic 20). FR-69…FR-71 do PR đang mở dùng.
- P2 (7): FR-18, FR-28, FR-29, FR-32, FR-47, FR-48, FR-49.
- P3 (11): FR-27, FR-33, FR-34, FR-35, FR-37, FR-38, FR-39, FR-40, FR-41, FR-42, FR-46.
- Phần muộn hơn bên trong FR P1: iOS của FR-1/FR-22/FR-31 (P3); "(từ P2)" ở FR-4 (đánh dấu trẻ em), FR-43 (tiếng Anh đủ); "(từ P3)" ở FR-4, FR-6, FR-13, FR-19 (giới hạn Gói). FR-48 (P2) có phần `app-ads.txt` từ P3.

**Q14 — năm tầng (đã giải 26/11/2026; epic và story theo đúng thứ tự này, tầng sau dựa tầng trước):**
1. **Nền móng:** khung app và đa ngôn ngữ (FR-43…FR-45), đăng nhập (FR-1), tạo Hộ (FR-3), mời, phân quyền và vòng đời Thành viên (FR-4…FR-6, làm sớm để Security Rules theo Vai trò đúng từ đầu), ghi offline và đồng bộ (FR-20), bản web (FR-21), cấu hình từ xa (FR-36).
2. **Sổ dùng được** (mốc chủ sản phẩm tự dùng song song với Money Manager): Tài khoản tiền và điều chỉnh số dư (FR-7, FR-8), Danh mục (FR-12), Quỹ chung (FR-13), ghi Giao dịch và lịch sử sửa (FR-14, FR-15), Nhập nhanh (FR-16), xem sổ (FR-25), Kỳ tuỳ chỉnh và báo cáo cơ bản (FR-23, FR-24).
3. **Chặn SM-1:** Quỹ riêng (FR-13), thẻ tín dụng (FR-9), Trả góp (FR-53), Chuyển khoản tính như Chi (FR-50), vay nợ và tài sản (FR-10), đa tiền tệ (FR-11), Giao dịch định kỳ (FR-17), Carry-over (FR-54), nhập từ Money Manager và từ Excel (FR-30, FR-57). Nhập từ MM làm sau khi đã có mọi loại Tài khoản tiền để nhập một lần là đủ; lấy file xuất mẫu từ máy đang dùng MM trước khi bắt đầu tầng này (§11).
4. **Ngang bằng Money Manager:** Ngân sách (FR-26), sao chép và sửa hàng loạt (FR-51, FR-52), Ghi chú theo ngày (FR-55), nhắc ghi sổ (FR-56), ảnh hoá đơn (FR-19), widget Android (FR-22), khoá app (FR-2), xu hướng nhiều khoảng (FR-24).
5. **Tinh chỉnh:** màu Thu/Chi, màn mở đầu Ngày/Lịch (cả hai thuộc FR-25), độ trong suốt widget (FR-22), đặt lại gợi ý ghi chú (FR-16).

**Cổng phát hành** (trước lần đầu lên kênh thử nghiệm Google Play): xuất dữ liệu và xoá tài khoản (FR-31, CR-10), chính sách bảo mật tối thiểu (CR-2), CR-1, CR-3.

**Không cắt phạm vi:** P1 chỉ phát hành khi đủ cả năm tầng, kể cả tầng 5. Thứ tự chỉ để sắp việc, không phải công cụ cắt phạm vi; P1 kéo dài thì chấp nhận ra chậm (§1.1, §11).

Ghi chú tách FR qua tầng: FR-13 (Quỹ chung tầng 2 / Quỹ riêng tầng 3); FR-24 (báo cáo cơ bản tầng 2 / xu hướng nhiều khoảng tầng 4); FR-25 (xem sổ tầng 2 / màu Thu/Chi, màn mở đầu tầng 5); FR-22 (widget tầng 4 / độ trong suốt tầng 5); FR-16 (Nhập nhanh tầng 2 / đặt lại gợi ý ghi chú tầng 5). FR-31 và CR-1/2/3/10 nằm ở Cổng phát hành, không gán tầng.

### Đối chiếu ngang bằng Money Manager

Nguồn: gap-money-manager.md (25/11/2026, đối chiếu MM Android 4.13.3 với PRD lúc còn FR-1…FR-49). Cột "Trạng thái gap" là nhãn cũ trong file gap; cột FR/phase là theo PRD final hiện tại.

| Tính năng Money Manager | Trạng thái trong gap (cũ) | FR trong PRD final | Phase hiện tại |
|---|---|---|---|
| Tạo/sửa/ẩn/xoá tài khoản, số dư ban đầu; khôi phục tài khoản đã xoá | ✅ (thiếu xoá/khôi phục) | FR-7 | P1 |
| Nhóm tài khoản, thu gọn/mở rộng nhóm | ❌ | FR-7 (Nhóm) | P1 |
| Sắp xếp thứ tự tài khoản | ❌ | FR-7 (Thứ tự) | P1 |
| Không tính số dư vào tổng (Include in totals) | ❌ | FR-7 (Tính vào tổng), FR-10 | P1 |
| Thẻ tín dụng: ngày chốt, ngày thanh toán, tài khoản trả, nút Pay, dư nợ/số phải trả | 🕒 P2 | FR-9 | P1 |
| Thẻ ghi nợ gắn tài khoản ngân hàng | ❌ | FR-7 (Thẻ ghi nợ) | P1 |
| Tiết kiệm, đầu tư, bảo hiểm, khoản vay, thấu chi, bất động sản | 🕒 P2 | FR-10 | P1 |
| Transfer-as-expense | ❌ | FR-50 | P1 |
| Xem chi tiết tài khoản theo Ngày/Tháng/Năm | ❌ | FR-7 (Chi tiết Tài khoản tiền) | P1 |
| Biểu đồ xu hướng tài sản | 🕒 P2 | FR-10 | P1 |
| Thu/Chi/Chuyển khoản, ghi chú, ngày giờ | ✅ | FR-14 | P1 |
| Phí chuyển khoản | ❌ | FR-14 | P1 |
| Số tiền âm trong khoản chi | ❌ | FR-14 | P1 |
| Đổi chiều From ⇄ To | ❌ | FR-14 | P1 |
| Máy tính trong ô số tiền | ✅ | FR-16 | P1 |
| Bookmark | ✅ | FR-16 (Mẫu giao dịch) | P1 |
| Sao chép giao dịch (ngày gốc/hôm nay) | ❌ | FR-51 | P1 |
| Autocomplete ghi chú, xoá lịch sử | ❌ | FR-16 (Tự hoàn thành ghi chú) | P1 (đặt lại gợi ý: tầng 5) |
| Sửa hàng loạt, chọn tất cả kết quả tìm kiếm | ❌ | FR-52, FR-25 | P1 |
| Lặp định kỳ (mỗi N) | ✅ | FR-17 | P1 |
| Lặp: hiện đúng ngày hay đầu tháng; xem trước lần lặp sắp tới | ❌ | FR-17 | P1 |
| Trả góp (n tháng, x/n, còn lại) | 🕒 P2 | FR-53 | P1 (chỉ thẻ tín dụng; ngoài thẻ dùng khoản vay FR-10) |
| Ảnh hoá đơn, nhiều ảnh, lưu ảnh | 🕒 P2 | FR-19 | P1 |
| Tag, tìm theo Tag | ✅ | FR-14, FR-25 | P1 |
| Tiền tệ phụ, tỷ giá từng giao dịch | 🕒 P3 | FR-11 | P1 |
| Bàn phím ngoài, màn ngang tablet | ➖ | (thay bằng FR-21 bản web) | — cố ý không làm |
| Lịch tháng Thu/Chi/Còn lại | ✅ | FR-25 (Lịch) | P1 |
| Xem theo Ngày/Tuần/Tháng/Tổng kết; so sánh các tháng | ❌ | FR-25 | P1 |
| Ghi chú theo ngày (Memo/Note), tìm được, gán màu | ❌ | FR-55, FR-25 | P1 |
| Chọn màn mở đầu (Ngày/Lịch) | ❌ | FR-25 | P1 (tầng 5) |
| Carry-over | ❌ | FR-54 | P1 |
| Thống kê theo Danh mục (biểu đồ tròn) | ✅ | FR-24 | P1 |
| Thống kê xu hướng nhiều tháng, đổi loại khoảng | 🕒 P3 | FR-24 (Xu hướng nhiều khoảng, Loại khoảng thời gian) | P1 (tầng 4); bảng so sánh mọi Danh mục qua N Kỳ = FR-27 P3 (không có trong MM theo gap) |
| Kỳ tuỳ chỉnh: ngày bắt đầu tháng | ✅ | FR-23 | P1 |
| Kỳ tuỳ chỉnh: ngày bắt đầu tuần | ❌ | FR-23 (cài đặt Hộ — khác MM có chủ đích) | P1 |
| Bộ lọc nhiều điều kiện, tìm kiếm | ✅ | FR-25 | P1 |
| Ngân sách theo Danh mục, biểu đồ so thực chi | 🕒 P2 | FR-26 | P1 |
| Mật mã (Passcode) | ✅ | FR-2 | P1 (tầng 4) |
| Nhắc ghi sổ hằng ngày (Alarm) | ❌ | FR-56 | P1 (web: mức cố gắng) |
| Đổi màu Thu/Chi | ❌ | FR-25 | P1 (tầng 5) |
| Giao diện sáng/tối | ✅ | FR-25 | P1 |
| Ngôn ngữ | ✅ | FR-43 | P1 |
| Bật/tắt Danh mục con | ❌ | FR-12 (cài đặt Hộ — khác MM có chủ đích) | P1 |
| Biểu tượng bút chì ở bảng chọn Danh mục khi ghi, mở cài đặt Danh mục | (không có trong gap) | FR-12 | P1 (Story 20.1, thêm 13/12/2026) |
| Chữ số thập phân cho tiền tệ | ➖ | FR-11 (theo chuẩn tiền tệ, Người dùng không tự chọn — khác MM) | P1 |
| Sao lưu Google Drive/trên máy/email, khôi phục | ➖/🕒 | NFR-9 (sao lưu máy chủ), FR-31 (xuất JSON), FR-49 (khôi phục) | NFR-9, FR-31: P1; FR-49: **P2** |
| Xuất/xem file Excel | 🕒 | FR-31 | P1 |
| Nhập hàng loạt từ Excel theo mẫu | ❌ | FR-57 | P1 |
| Chuyển dữ liệu sang máy mới | ➖ | (đăng nhập là có dữ liệu, FR-1/FR-20) | — |
| PC Manager qua Wi-Fi | ➖ | FR-21 | P1 |
| Widget ghi nhanh (3 kiểu), độ trong suốt | 🕒 P2 | FR-22 | P1 Android (độ trong suốt tầng 5); iOS P3 |
| Đồng bộ nhiều thiết bị | ➖ (MM không có) | FR-20 | P1 |

Cờ cần lưu ý:
- Không còn tính năng MM nào trong file gap mà PRD final thiếu FR. Mọi mục ❌/🕒 trong gap đã được đưa vào FR P1 (file gap đã cũ, nhãn ❌/🕒 không còn đúng).
- Không phải P1: chỉ **khôi phục từ file sao lưu** (MM có restore; OurMoney FR-49 là P2) — được bù bằng sao lưu máy chủ NFR-9 (P1). Và widget iOS (P3; iPhone ở P1 dùng bản web, không widget).
- Khác MM có chủ đích (dev không được "sửa" theo MM): bật/tắt Danh mục con và ngày đầu tuần/ngày bắt đầu Kỳ là cài đặt Hộ; số chữ số thập phân theo chuẩn tiền tệ; bản web không khoá app mobile.
- Các tính năng MM khác mà gia đình đang dùng nhưng không có trong file gap thì theo quy tắc Money Manager §0 (chi tiết chưa viết → theo MM 4.13.3).

### Câu hỏi mở và giả định ảnh hưởng P1

Chỉ những điểm còn mở mà dev gặp khi làm P1.

A. Kiểm tra trên máy đang dùng Money Manager (§11 — chủ sản phẩm kiểm tra; FR-9 và FR-50 **trước bước kiến trúc**, còn lại trước khi làm FR đó):
| # | Điểm cần kiểm tra | Chặn FR | Tầng |
|---|---|---|---|
| 1 | Số phải trả của thẻ khi có Trả góp (chỉ cộng phần đến hạn, không cả khoản) | FR-9, FR-53 | 3 (nhưng chặn kiến trúc) |
| 2 | Chuyển khoản ra khỏi tài khoản Transfer-as-expense không tính Thu; khoản này hiện thành dòng riêng tên Tài khoản tiền đích trong báo cáo theo Danh mục | FR-50, FR-24 | 3 (chặn kiến trúc) |
| 3 | Thẻ ghi nợ trừ vào tài khoản liên kết thế nào | FR-7 | 2 |
| 4 | Thu/Chi của Tài khoản tiền đã xoá ẩn khỏi sổ/báo cáo tới khi khôi phục; khôi phục không giới hạn thời gian; Chuyển khoản với tài khoản còn dùng vẫn hiện | FR-7 | 2 |
| 5 | Thấu chi và bất động sản hành xử như nhóm Overdrafts / tài sản khác của MM | FR-10 | 3 |
| 6 | Không ghi Thu/Chi bằng tiền tệ khác tiền tệ Tài khoản tiền | FR-11 | 3 |
| 7 | "Đầu tháng" của lặp = đầu Kỳ Hộ; lần lặp hiện trước tính vào Số dư/báo cáo theo ngày của nó | FR-17 | 3 |
| 8 | Đổi ngày bắt đầu Kỳ áp ngay, tính lại mọi Kỳ cả báo cáo lẫn Ngân sách | FR-23, FR-26 | 2 |
| 9 | Cách xem Tuần: tuần đầu/cuối Kỳ bị cắt ở ranh giới Kỳ | FR-25 | 2 |
| 10 | Carry-over: chuỗi bắt đầu từ Kỳ đầu tiên có Giao dịch; chỉ hiện ở Ngày/Lịch/Tổng kết; không vào báo cáo/Ngân sách | FR-54 | 3 |

B. Cần đầu vào thật trước khi làm:
- ~~File xuất Excel/CSV mẫu thật từ máy đang dùng Money Manager~~ → đã có (06/12/2026): Excel, một sheet 12 cột; Story 9.2 đã sửa theo file thật (`docs/money-manager-export-format.md`, `sprint-change-proposal-2026-12-06-mm-import.md`).

C. Giả định P1 khác cần chốt (không có câu hỏi Q riêng, nhưng dev sẽ gặp khi viết AC):
- Thời hạn Lời mời 7 ngày, thu hồi được → FR-4.
- Người ghi có được tạo/sửa Danh mục không (mặc định Không) → FR-5, FR-12.
- Xoá mềm 30 ngày → FR-14, FR-52.
- Ngưỡng đồng hồ lệch 5 phút cho xung đột sửa → FR-15 (AD-12).
- Nguồn tỷ giá tự động "do kiến trúc chọn"; không đổi Tiền chính khi đã có Giao dịch; tỷ giá cho số dư ban đầu → FR-11.
- Ngày đầu tuần mặc định Thứ Hai → FR-23.
- Bộ cột file Excel mẫu → FR-57, FR-31.
- Danh mục "Phí" trong bộ mặc định → FR-14, FR-12.
- Cách ghi chú "không gồm Quỹ riêng của người khác" trên báo cáo do UX chốt → FR-13, FR-24.
- Kiểu widget cụ thể (3 kiểu như MM) do UX chốt → FR-22.
- Bộ Danh mục mặc định (nội dung) theo ngôn ngữ người tạo Hộ — PRD không liệt kê → FR-3, FR-12, FR-44.
- Ai điều chỉnh số dư (FR-8) của Quỹ riêng: FR-8 chỉ ghi "Chủ hộ" nhưng Chủ hộ không xem được Quỹ riêng của người khác (FR-13) — PRD không nói chủ Quỹ có được điều chỉnh không → FR-8, FR-13. (Khoảng trống, không phải câu hỏi đã ghi trong PRD.)

D. Câu hỏi mở §12 có ảnh hưởng P1:
- Q1 (tên app, tên miền) — `applicationId` đã chốt `com.ourmoney.app` (27/11/2026, Story 1.1). Tên hiển thị và tên miền còn mở, chốt trước Epic 5: ảnh hưởng link xoá tài khoản công khai (FR-31/CR-10), chính sách bảo mật tối thiểu (CR-2), manifest PWA (Story 1.9).
- Q7 phần còn mở: giữ bằng chứng đồng ý (CR-1) bao lâu sau khi xoá tài khoản → FR-31, CR-1.
- Q8 (câu hỏi mô hình dữ liệu trước kiến trúc, addendum §5) — PRD còn trỏ tới; kiến trúc đã có (AD-x) nên có thể đã giải phần lớn, cần kiểm lại với architecture spine.
- Q3, Q5, Q12 không chặn P1 (giới hạn Gói từ P3; Thành viên trẻ em từ P2), nhưng FR-36 (P1) phải có chỗ cấu hình các giới hạn này.

---
Số lượng: FR = 57 (P1: 39, P2: 7, P3: 11 — FR-22 đếm ở P1). NFR = 12 xuyên suốt + 2 AI + 3 L10N = 17. CR = 10. UJ = 6.

### Quyết định của chủ sản phẩm khi chốt yêu cầu (26/11/2026)

Bảy chỗ lệch giữa các nguồn, chủ sản phẩm chốt theo đề xuất. Story viết AC theo các quyết định này; khi khác với dòng tương ứng ở trên, theo bảng này.

| # | Chỗ lệch | Quyết định |
|---|---|---|
| D-1 | FR-8 chỉ cho Chủ hộ điều chỉnh số dư, nhưng Chủ hộ không thấy Quỹ riêng của người khác (FR-13) | Chủ Quỹ riêng tự điều chỉnh số dư Quỹ riêng của mình; Chủ hộ điều chỉnh các Tài khoản tiền còn lại. |
| D-2 | CR-2 cần chính sách bảo mật từ P1, nhưng website (FR-48) là P2 | Trang chính sách bảo mật tối thiểu tiếng Việt đặt trên Cloudflare Workers Static Assets, cạnh trang xoá tài khoản; thuộc story Cổng phát hành. |
| D-3 | File xuất: FR-31 ghi "Quỹ riêng", EXPERIENCE (HV-2) ghi "Quỹ riêng của Lan" | Theo PRD: Chuyển khoản vào/ra Quỹ riêng của người khác ghi là "Quỹ riêng", không kèm tên. |
| D-4 | S8 có trạng thái "đang chờ xoá… hoàn tất trong thời hạn", trái FR-31/AD-16 | Theo PRD: dữ liệu đang dùng xoá ngay; chỉ bản sao lưu giữ tối đa 14 ngày. Sửa câu chữ S8 cho khớp. |
| D-5 | FR-30 nhập tay "số phần đã trả" của Trả góp, FR-53 tính từ chu kỳ sao kê | Theo FR-53 và UX-Q20: tính sẵn từ chu kỳ sao kê đã chốt, không cho sửa tay. |
| D-6 | FR-22 nói chạm Mẫu trên widget là ghi một chạm, HV-14 mở S11 điền sẵn (UX-Q10) | Chủ sản phẩm kiểm tra hành vi Money Manager; trong lúc chờ, AC viết theo HV-14 (mở S11 điền sẵn), đổi sau nếu MM lưu thẳng. |
| D-7 | Bộ Danh mục mặc định chưa được định nghĩa | Dùng bộ Danh mục mặc định của Money Manager bản tiếng Việt, thêm Danh mục "Phí" (FR-14). |

### FR Coverage Map

Ký hiệu: `(1/2)`, `(2/3)`… = FR trải qua nhiều epic theo tầng Q14. NFR và UX-DR không map theo epic mà được gắn vào AC của từng story (bước 3).

| FR | Epic | Nội dung |
|---|---|---|
| FR-1 | Epic 1 | Đăng nhập Google/email, đăng xuất an toàn khi còn Giao dịch chưa đồng bộ |
| FR-2 | Epic 12 | Khoá app bằng PIN/vân tay (kể cả PIN trên web) |
| FR-3 | Epic 2 | Tạo Hộ, Kỳ, Tiền chính, Danh mục mặc định (D-7) |
| FR-4 | Epic 2 | Mời Thành viên bằng link/mã |
| FR-5 | Epic 2 | Phân quyền theo Vai trò ở giao diện và máy chủ |
| FR-6 | Epic 2 | Vòng đời Thành viên |
| FR-7 | Epic 3, Epic 4 (điền sẵn ở chi tiết Tài khoản tiền; tab Tài khoản) | Tài khoản tiền, nhóm, Tính vào tổng; Story 4.12 điền sẵn Tài khoản tiền khi ghi từ S26/S27; Story 4.18, 4.19 bố cục S24/S26 và tab Tài khoản |
| FR-8 | Epic 3 | Điều chỉnh số dư (D-1 áp ở Epic 6 cho Quỹ riêng) |
| FR-9 | Epic 7 | Thẻ tín dụng, sao kê |
| FR-10 | Epic 7 | Vay nợ và tài sản |
| FR-11 | Epic 7 | Đa tiền tệ |
| FR-12 | Epic 3, Epic 4 (icon Danh mục) | Danh mục; xoá Danh mục (Story 3.18, thêm 07/12/2026); màu icon theo họ màu (Story 4.21); sửa Danh mục từ bảng chọn khi ghi (Story 20.1, Epic 20) |
| FR-13 | Epic 3 (1/2), Epic 6 (2/2) | Quỹ chung + lớp dữ liệu sẵn cho Quỹ riêng (tầng 2) / Quỹ riêng (tầng 3) |
| FR-14 | Epic 3 | Ghi Giao dịch, phí, số âm, xoá mềm |
| FR-15 | Epic 3 | Lịch sử sửa |
| FR-16 | Epic 3 (1/2), Epic 13 (2/2) | Nhập nhanh, Mẫu / đặt lại gợi ý ghi chú |
| FR-17 | Epic 8 | Giao dịch định kỳ |
| FR-18 | — | P2, ngoài phạm vi lần này |
| FR-19 | Epic 11 | Ảnh hoá đơn |
| FR-20 | Epic 2 (1/2), Epic 3 (2/2) | Đọc dữ liệu Hộ offline, trạng thái đồng bộ / `LedgerWriter`, outbox, đồng bộ sổ, ghi Giao dịch offline |
| FR-21 | Epic 1 | Bản web PWA, ghi nhanh trên trình duyệt điện thoại |
| FR-22 | Epic 12 (1/2), Epic 13 (2/2) | Widget Android (D-6), lối tắt ghi nhanh: thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app Android và bản web (Story 12.6–12.8, thêm 07/12/2026) / độ trong suốt widget |
| FR-23 | Epic 4 | Kỳ tuỳ chỉnh |
| FR-24 | Epic 4 (1/2), Epic 10 (2/2) | Báo cáo cơ bản / xu hướng nhiều khoảng |
| FR-25 | Epic 3 (1/3), Epic 4 (2/3), Epic 13 (3/3) | Sổ theo Ngày cơ bản / Tuần, Tháng, Lịch, Tổng kết, tìm kiếm, lọc, tiêu đề ngày chạm để ghi (Story 4.12), khối ngày, dải tổng, đầu Sổ ghim (Story 4.13, 4.14), Ghi nhanh ba ô và Sổ tối (Story 4.20), kiểu màu icon Danh mục (Story 4.21) / màu Thu/Chi, màn mở đầu |
| FR-26 | Epic 10 | Ngân sách cơ bản |
| FR-27 | — | P3, ngoài phạm vi lần này |
| FR-28 | — | P2, ngoài phạm vi lần này |
| FR-29 | — | P2, ngoài phạm vi lần này |
| FR-30 | Epic 9 | Nhập từ Money Manager (D-5) |
| FR-31 | Epic 5 (1/2), Epic 6 (2/2) | Xuất dữ liệu, xoá tài khoản/Hộ (D-3, D-4) / mở rộng xuất, xoá cho vùng riêng |
| FR-32 | — | P2, ngoài phạm vi lần này |
| FR-33 | — (Epic 18, Story 18.1, 18.2: phần quyền lợi do máy chủ quyết và webhook) | P3; màn mua chưa có epic |
| FR-34 | — (Epic 18, Story 18.1: tính lại Gói khi rời Hộ) | P3; chọn Người ghi giữ quyền chưa có epic |
| FR-35 | Epic 17 | Quảng cáo Gói Miễn phí: nền và cổng (17.1), thẻ native Home và Sổ (17.2), banner (17.3), video sau khi lưu (17.4); thêm 11/12/2026; banner AdSense bản web (17.6), thêm 29/12/2026 |
| FR-36 | Epic 1 | Cấu hình từ xa |
| FR-37 | — | P3, ngoài phạm vi lần này |
| FR-38 | — | P3, ngoài phạm vi lần này |
| FR-39 | — | P3, ngoài phạm vi lần này |
| FR-40 | — (Epic 17, Story 17.5: chỉ phần video có thưởng) | P3; hạn mức Lượt AI chưa có epic |
| FR-41 | — | P3, ngoài phạm vi lần này |
| FR-42 | — | P3, ngoài phạm vi lần này |
| FR-43 | Epic 1 | Chọn ngôn ngữ giao diện |
| FR-44 | Epic 1 | Dữ liệu người dùng không bị dịch |
| FR-45 | Epic 1 | Định dạng theo ngôn ngữ |
| FR-46 | — | P3, ngoài phạm vi lần này |
| FR-47 | — | P2, ngoài phạm vi lần này |
| FR-48 | — | P2 (trang chính sách tối thiểu P1 thuộc Epic 5, D-2) |
| FR-49 | — | P2, ngoài phạm vi lần này |
| FR-50 | Epic 7 | Chuyển khoản tính như Chi |
| FR-51 | Epic 11 | Sao chép Giao dịch |
| FR-52 | Epic 11 | Sửa hàng loạt |
| FR-53 | Epic 7 | Trả góp (D-5) |
| FR-54 | Epic 8 | Carry-over |
| FR-55 | Epic 11 | Ghi chú theo ngày |
| FR-56 | Epic 12 | Nhắc ghi sổ hằng ngày, nút "Ghi ngay" trên Android |
| FR-57 | Epic 9 | Nhập hàng loạt từ Excel theo mẫu |
| FR-58 | Epic 14 | Kết nối AI qua MCP; URL máy chủ dạng `run.app` cho claude.ai (Story 20.2, Epic 20) |
| FR-59 | Epic 14 | AI đọc sổ qua MCP |
| FR-60 | Epic 14 | AI đề xuất, Thành viên xác nhận |
| FR-61 | Epic 12 | Thông báo chung từ OurMoney: đẩy qua topic FCM, banner Home qua Remote Config, route ưu đãi cho flash sale (Story 12.9, thêm 08/12/2026) |
| FR-62 | Epic 15 | Đám tiệc |
| FR-63 | Epic 15 | Chi phí và Thu của Đám tiệc |
| FR-64 | Epic 15 | Khách mời và Tiền mừng |
| FR-65 | Epic 15 | Tổng kết, biểu đồ và Excel của Đám tiệc |
| FR-66 | Epic 16 | Tài khoản vàng (và vàng mừng ở Đám tiệc, Story 16.5) |
| FR-67 | Epic 16 | Giá quy đổi và giá trị của vàng |
| FR-68 | Epic 16 | Cập nhật giá vàng và tỷ giá tự động |
| FR-69 | Epic 18 | Nguồn quyền lợi Gói (18.1, 18.2); thêm 11/12/2026 |
| FR-70 | Epic 18 | Mã ưu đãi (18.6) |
| FR-71 | Epic 18 | Trang quản trị, thống kê, gian lận (18.3, 18.4, 18.5, 18.7) |
| FR-72 | Epic 21 (bật, đồng ý, lối vào); Epic 23 (xoá hẳn, rời Hộ) | Bật Ăn uống cho Hộ và đồng ý |
| FR-73 | Epic 21 | Hồ sơ ăn uống và mục tiêu |
| FR-74 | Epic 21 | Thực phẩm |
| FR-75 | Epic 21 | Thực đơn và Hôm nay |
| FR-76 | Epic 22 | Đi chợ |
| FR-77 | Epic 22 | Cân nặng, thâm hụt và bảng 7 tuần |
| FR-78 | Epic 21 | Nhập file Excel Ăn uống |
| FR-79 | Epic 23 | Thực đơn từ AI qua MCP |

**CR ở P1:** CR-1 → Epic 1 (đồng ý, bằng chứng) và Epic 5 (rút lại); CR-2 (bản tối thiểu) → Epic 5; CR-3 → Epic 5, phần Quỹ riêng ở Epic 6, phần Ăn uống ở Epic 23; CR-10 → Epic 5; CR-12 → Epic 21 (đồng ý, bằng chứng) và Epic 23 (xoá hẳn, chính sách).

**UJ ở P1:** UJ-1 → Epic 2 + Epic 9; UJ-2 → Epic 3, đủ hết các bước (PIN trên web) khi xong Epic 12; UJ-3 → Epic 4 + Epic 7; UJ-5 → Epic 8; UJ-7 → Epic 15; UJ-8 → Epic 21 (bước 1–3), Epic 22 (bước 4–6), Epic 23 (bước 7 và cả luồng).

Kiểm tra: 58 FR P1 đều có epic (FR-72…FR-79 → Epic 21–23 thêm 13/12/2026; 39 ban đầu, FR-58…FR-60 thêm 06/12/2026, FR-61 thêm 08/12/2026, FR-62…FR-65 → Epic 15 và FR-66…FR-68 → Epic 16 thêm 08/12/2026; phần vàng của FR-64 ở Story 16.5); 18 FR P2/P3 ghi rõ ngoài phạm vi, trừ FR-35 (Epic 17, P3, thêm 11/12/2026), phần video có thưởng của FR-40 (Story 17.5) và phần quyền lợi máy chủ của FR-33, FR-34 (Epic 18); FR-69…FR-71 (P3, thêm 11/12/2026) có Epic 18.

Epic 20 (thêm 13/12/2026) không thêm FR: Story 20.1 mở rộng FR-12, Story 20.2 sửa URL của FR-58, Story 20.3 và 20.4 là hiệu năng (NFR-5) trên các màn của FR-7, FR-14, FR-16, FR-17, FR-24, FR-25, FR-26, không đổi hành vi.

Epic 20 (thêm 13/12/2026) không thêm FR: Story 20.1 mở rộng FR-12, Story 20.2 sửa URL của FR-58, Story 20.3 và 20.4 là hiệu năng (NFR-5) trên các màn của FR-7, FR-14, FR-16, FR-17, FR-24, FR-25, FR-26, không đổi hành vi.

## Epic List

Phạm vi: P1, theo năm tầng Q14; mỗi epic chỉ dựa vào các epic trước nó. Cấu trúc đã qua Advanced Elicitation (War Room + Focus Group, 26/11/2026), áp 7 điều chỉnh P1–P7.

**Quy ước chung cho mọi story (P4):** mỗi story có màn hình làm luôn bố cục compact và expanded (điện thoại một cột, máy tính có sidebar, `book-table`, `record-form-panel`) theo EXPERIENCE §Responsive; không dồn responsive về cuối.

**Lệch có chủ đích so với Q14 (P2):** phần ghi của FR-20 (`LedgerWriter`, outbox, đồng bộ sổ) chuyển từ tầng 1 sang đầu tầng 2 (Epic 3), vì AD-20 cần hình dạng Giao dịch (AD-8) có trước. Vẫn làm trước mọi màn ghi sổ. Tầng 1 giữ phần đọc dữ liệu Hộ khi offline và chỉ báo trạng thái đồng bộ.

**Cổng phát hành kéo lên sau tầng 2 (P5):** Epic 5 làm ngay sau Epic 4. Job đẩy AAB lên Google Play trong CI tắt cho tới khi Epic 5 xong.

**Quy tắc chung áp cho mọi story (rà độ phủ UX-DR):** mọi story có giao diện tuân theo, và code review kiểm theo: Do's and Don'ts của DESIGN (UX-DR89–UX-DR103); nền tảng và anti-pattern của EXPERIENCE (UX-DR104–UX-DR117); giọng văn, từ vựng và định dạng số tiền/ngày (UX-DR282–UX-DR294); không kéo để làm mới, không vuốt dòng để xoá, không chuông thông báo trong app (UX-DR243); rung chỉ bổ sung, tôn trọng giảm độ trong suốt/tương phản cao (UX-DR323); bộ biểu tượng Material Symbols Outlined (UX-DR28); `button-primary`, `button-text`, `skeleton` theo token (UX-DR30, UX-DR31, UX-DR40). UX-DR276 (Quỹ chung chỉ đọc vì vượt giới hạn Gói) chỉ có từ P3, không làm trong P1.

**Tầng 1 — Nền móng**

### Epic 1: Mở app, đăng nhập và đồng ý — trên Android lẫn web
Người trong nhà cài app Android hoặc mở bản web trên iPhone, đăng nhập bằng Google/email, đồng ý xử lý dữ liệu, và thấy app tiếng Việt với khung điều hướng đúng thiết kế. Story 1.1 dựng khung theo seed của spine (dev/prod, flavor, CI với job Google Play tắt, lint, Crashlytics theo đồng ý, App Check, token/theme DESIGN).
**FRs covered:** FR-1, FR-21, FR-25 (chủ đề màu, Story 1.11), FR-36, FR-43, FR-44, FR-45 · **CR:** CR-1 (đồng ý + bằng chứng)

### Epic 2: Một Hộ chung, đúng người đúng quyền
Minh tạo Hộ, mời Lan qua Zalo, Lan vào bằng iPhone; Vai trò được áp ở máy chủ; thay đổi của Hộ hiện trên máy kia trong vài giây và xem được khi mất mạng. Gồm Security Rules + test Emulator, 6 Command Hộ/Thành viên, `memberships` (nền cho Quỹ riêng).
**FRs covered:** FR-3, FR-4, FR-5, FR-6, FR-20 (đọc dữ liệu Hộ offline, chỉ báo trạng thái đồng bộ)

**Tầng 2 — Sổ dùng được**

### Epic 3: Ghi sổ hằng ngày, kể cả khi mất mạng
Mở đầu bằng lõi ghi: domain tiền/Kỳ, hình dạng Giao dịch, `LedgerWriter` + outbox + đồng bộ sổ; `AccountRef` đủ các loại kể cả `PrivateFundOf`, `LedgerWriter` biết chọn vùng và khung Rules vùng riêng sẵn sàng (P1). Rồi tạo Tài khoản tiền (nhóm, Tính vào tổng), Danh mục, Quỹ chung; ghi Thu/Chi/Chuyển khoản (phí, số âm) kể cả dưới hầm không sóng; ghi nhanh bằng Mẫu; Lịch sử sửa; Sổ theo Ngày cơ bản có dấu chờ đồng bộ (P3).
**FRs covered:** FR-7, FR-8, FR-12, FR-13 (Quỹ chung + lớp dữ liệu Quỹ riêng), FR-14, FR-15, FR-16, FR-20 (ghi), FR-25 (Sổ Ngày cơ bản) · **UJ:** UJ-2 — đủ bước PIN trên web khi xong Epic 12 (P7)

### Epic 4: Xem sổ, Kỳ và báo cáo cơ bản
Sổ theo Tuần/Tháng/Lịch/Tổng kết, tìm kiếm và lọc, Kỳ tuỳ chỉnh, báo cáo theo Danh mục và Quỹ. Hết epic này là mốc chủ sản phẩm tự dùng song song Money Manager — trên một **Hộ thử** (P6).
**FRs covered:** FR-23, FR-24 (cơ bản), FR-25 (Tuần, Tháng, Lịch, Tổng kết, tìm, lọc, tiêu đề ngày), FR-12 (icon Danh mục), FR-7 và FR-14 (điền sẵn khi ghi, Story 4.12); bố cục gọn và điều hướng mới từ rà soát UX 08/12/2026 (Story 4.13–4.19, làm trước Epic 11; chỉ đổi cách bày của FR-5, FR-7, FR-8, FR-10, FR-13, FR-14, FR-15, FR-24, FR-25, FR-26); Ghi nhanh ba ô, Sổ rõ hơn ở chế độ tối và màu icon Danh mục (Story 4.20, 4.21, Sprint Change Proposal 10/12/2026; FR-12, FR-25)

**Cổng phát hành**

### Epic 5: Quyền với dữ liệu và sẵn sàng lên Google Play
Xuất dữ liệu; xoá tài khoản/cả Hộ trong app và qua link web; rút lại đồng ý; trang chính sách bảo mật tối thiểu trên Cloudflare. Sau epic này mới bật job đẩy lên kênh thử nghiệm Google Play.
**FRs covered:** FR-31 (sổ chung) · **CR:** CR-1 (rút lại), CR-2, CR-3, CR-10 · **Quyết định:** D-2, D-4

**Tầng 3 — Chặn SM-1**

### Epic 6: Quỹ riêng
Mỗi Thành viên có Quỹ riêng người khác (kể cả Chủ hộ) không thấy; người khác chỉ chuyển vào được. Làm giao diện, `PinIncomingPrivateTransfers`, `repin`, đổi vùng (AD-22), rà kín mọi bề mặt; mở rộng xuất và xoá (Epic 5) cho vùng riêng.
**FRs covered:** FR-13 (Quỹ riêng), FR-31 (vùng riêng) · **CR:** CR-3 (phần Quỹ riêng) · **Quyết định:** D-1, D-3

### Epic 7: Mọi loại Tài khoản tiền như Money Manager
Thẻ tín dụng có sao kê và Trả góp; tiết kiệm, bảo hiểm, đầu tư, khoản vay, thấu chi, bất động sản; Chuyển khoản tính như Chi; đa tiền tệ kể cả Chuyển khoản khác tiền tệ.
**FRs covered:** FR-9, FR-10, FR-11, FR-50, FR-53 · **Quyết định:** D-5 · **UJ:** UJ-3

### Epic 8: Sổ tự chạy — Giao dịch định kỳ và Carry-over
Tiền học của Bin tự hiện mỗi Kỳ; số dư chuyển sang Kỳ sau đúng như Money Manager.
**FRs covered:** FR-17, FR-54 · **UJ:** UJ-5 (phần P1)

### Epic 9: Chuyển cả nhà từ Money Manager sang trong một buổi tối
Nhập file Money Manager — file xuất Excel hoặc file sao lưu `.mmbak` (Story 9.5, thêm 11/12/2026) — (nhập lại không trùng) và nhập hàng loạt từ Excel mẫu, vào **Hộ mới của gia đình**; Hộ thử của mốc tầng 2 xoá bằng Epic 5 (P6). File xuất mẫu thật đã có (06/12/2026), file sao lưu thật đã phân tích cấu trúc (10/12/2026).
**FRs covered:** FR-30, FR-57 · **UJ:** UJ-1

**Tầng 4 — Ngang bằng Money Manager**

### Epic 10: Ngân sách và xu hướng
Đặt Ngân sách theo Danh mục, sao từ Kỳ trước; xem xu hướng nhiều khoảng.
**FRs covered:** FR-26, FR-24 (xu hướng)

### Epic 11: Thao tác sổ nâng cao
Sao chép Giao dịch, sửa hàng loạt, Ghi chú theo ngày, ảnh hoá đơn (đính kèm offline, tải lên sau).
**FRs covered:** FR-19, FR-51, FR-52, FR-55

### Epic 12: Nhắc ghi sổ, widget và khoá app
Nhắc ghi sổ hằng ngày (web mức cố gắng), widget Android, lối tắt ghi nhanh (thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app Android và bản web; thêm 07/12/2026), khoá PIN/vân tay (PIN trên web), thông báo chung từ OurMoney (đẩy và banner Home; thêm 08/12/2026).
**FRs covered:** FR-2, FR-22, FR-56, FR-61 · **Quyết định:** D-6

**Tầng 5 — Tinh chỉnh**

### Epic 13: Tinh chỉnh theo thói quen
Màu Thu/Chi, màn mở đầu Ngày/Lịch, độ trong suốt widget, đặt lại gợi ý ghi chú.
**FRs covered:** FR-16, FR-22, FR-25 (phần tinh chỉnh)

### Epic 14: Kết nối AI bên ngoài qua MCP
Thành viên nối Claude (hoặc AI khác hỗ trợ MCP) với sổ của mình: AI đọc sổ đúng phạm vi người đó thấy và đề xuất thêm, sửa, xoá; mọi thay đổi chỉ vào sổ khi Thành viên xác nhận trong app.
**FRs covered:** FR-58, FR-59, FR-60

### Epic 15: Đám tiệc — chi phí, Khách mời và Tiền mừng
Gia đình ghi một đám cưới, thôi nôi, tân gia hay tang lễ: Ngân sách, khoản Chi và Thu gắn Đám tiệc ngay trong sổ, danh sách Khách mời và Tiền mừng, tổng kết Thu, Chi, Tổng (Thu − Chi) với biểu đồ, nhập Khách mời và Chi phí từ Excel mẫu, xuất Đám tiệc ra Excel. Thêm 08/12/2026, chạy sau Epic 14 (Vuong xác nhận 08/12); chỉ có ở OurMoney. Quà hiện vật của Khách mời chỉ ghi chú; vàng mừng vào Tài khoản vàng ở Epic 16.
**FRs covered:** FR-62, FR-63, FR-64, FR-65 · **UJ:** UJ-7

### Epic 16: Vàng và giá thị trường — Tài khoản vàng, giá quy đổi, giá vàng và tỷ giá tự động
Gia đình lập Tài khoản vàng theo chỉ, lượng hay gram, thấy số vàng đáng bao nhiêu tiền; mua, bán, nhận, mừng vàng ghi như mọi Giao dịch; app gợi ý giá vàng và tỷ giá lấy từ nguồn công khai, Chủ hộ áp dụng hoặc bật tự áp dụng; Giao dịch cũ không đổi; vàng mừng ở Đám tiệc vào Tài khoản vàng. Thêm 08/12/2026, chạy sau Epic 15 (chỉ Story 16.5 cần Epic 15); chỉ có ở OurMoney.
**FRs covered:** FR-66, FR-67, FR-68 (và phần vàng của FR-64, Quỹ riêng bằng vàng theo FR-13)

**Ăn uống (thêm 13/12/2026, Sprint Change Proposal 2026-12-13-nutrition):** Epic 21 → 22 → 23 chạy **ngay sau Epic 16**, trước Story 9.5 và Epic 20 (Vuong quyết định 13/12/2026). Mỗi epic ra một phần dùng được: sau Epic 21 gia đình bỏ được file Excel cho việc xem và đánh dấu thực đơn hằng ngày; sau Epic 22 có đi chợ và theo dõi cân; Epic 23 thêm thực đơn AI và quyền dữ liệu. Chỉ có ở OurMoney, không theo Money Manager.

### Epic 21: Ăn uống — nền móng, hồ sơ, Thực phẩm, nhập Excel và Hôm nay
Chủ hộ bật Ăn uống cho Hộ (đồng ý dữ liệu sức khoẻ), lập hồ sơ và mục tiêu kcal cho từng người như file Excel của gia đình, quản lý Thực phẩm, nhập file Excel đang dùng, rồi cả nhà xem thực đơn hôm nay, mai, ngày bất kỳ, đánh dấu Đã ăn / Không ăn, đổi lượng, thêm món, và thấy kcal, protein so với mục tiêu ngày và tuần. Dữ liệu không phải sổ: kho và cổng ghi riêng.
**FRs covered:** FR-72, FR-73, FR-74, FR-75, FR-78 · **UJ:** UJ-8 (bước 1–3) · **CR:** CR-12 (đồng ý, bằng chứng)

### Epic 22: Ăn uống — đi chợ và theo dõi cân nặng
Từ thực đơn, cả nhà có danh sách đi chợ cho một khoảng bữa, gộp và nhóm theo Thực phẩm, đánh dấu "Đã mua" dùng chung thấy ngay trên máy người khác, gửi qua Zalo; mỗi người ghi cân nặng, xem biểu đồ so với kế hoạch, thâm hụt calo và bảng 7 tuần.
**FRs covered:** FR-76, FR-77 · **UJ:** UJ-8 (bước 4–6)

### Epic 23: Ăn uống — thực đơn AI qua MCP và quyền dữ liệu
AI của Thành viên (claude.ai qua kết nối MCP của Epic 14) đọc Thực phẩm, hồ sơ, mục tiêu, thực đơn và đề xuất thực đơn 1–7 ngày; app xem trước rồi Áp dụng hoặc Bỏ. Hoàn thiện quyền dữ liệu sức khoẻ (xoá hẳn, xuất, chính sách) và rà responsive, hiệu năng, automation cả module.
**FRs covered:** FR-79, phần còn lại của FR-72 (xoá hẳn, rời Hộ) · **UJ:** UJ-8 (bước 7) · **CR:** CR-12 (chính sách, xoá)

### Epic 19: Giao diện Calm Layers
Làm mới thị giác cả app theo "Calm Layers" (Vuong chốt 11/12/2026): ba tầng nền → thẻ → ô nhập, mọi nhóm nội dung trong thẻ, nút tách khỏi ô nhập, chữ tương phản cao, một con số chính mỗi màn với thẻ hero, một kiểu bộ chọn, chủ đề màu chỉ đổi màu nhấn, font Inter. Chỉ thị giác: không đổi hành vi, dữ liệu hay tính năng PRD. *(Epic 15–18 do các PR đang mở dùng; số 19 để tránh trùng.)*
**FRs covered:** FR-25 (phần hiển thị), NFR-11; không có FR mới

### Epic 20: Hoàn thiện: sửa nhanh Danh mục, kết nối claude.ai và hiệu năng
Chủ hộ sửa Danh mục ngay từ bảng chọn Danh mục khi đang ghi rồi quay lại form như cũ (theo Money Manager); S41 đưa URL máy chủ MCP dạng `run.app` để claude.ai kết nối qua OAuth; danh sách dài dựng lười và màn chỉ dựng lại phần đổi, để app nhanh và mượt mà không đổi giao diện, giữ hiệu ứng mờ của thanh trên và thanh dưới. Thêm 13/12/2026, chạy sau Story 9.5 bằng `run_epic.sh 20 --batch`.
**FRs covered:** FR-12 (sửa Danh mục từ bảng chọn), FR-58 (URL máy chủ); NFR-5, NFR-11; không có FR mới

### Epic 24: Dùng thật trên web — sửa theo phản hồi của gia đình
Bản web `prod` trên tên miền riêng, nhập file lớn nhanh, tài khoản chung và riêng, giá vàng và tỷ giá điền sẵn, web nhẹ trên điện thoại, cỡ chữ theo máy, xoá nhóm thừa.
**FRs covered:** phần bổ sung của FR-7, FR-11, FR-13, FR-67, FR-68; không có FR mới

**P3 — Ra mắt thương mại** (thêm 11/12/2026)

### Epic 17: Quảng cáo ở Gói Miễn phí
Hộ ở Gói Miễn phí trên app mobile thấy quảng cáo vừa phải ở bốn chỗ đã chốt (thẻ native ở Home và Sổ, banner ở màn xem, đôi khi video sau khi lưu), không bao giờ trong luồng ghi; Premium bỏ hết; video có thưởng cho thêm Lượt AI. Xây sau công tắc `ads_enabled` (mặc định tắt); bật trên `prod` cùng epic Gói trả phí. Epic P3 đầu tiên vì chưa có epic Gói hay Trợ lý AI (sprint-change-proposal-2026-12-11-ads.md).
**FRs covered:** FR-35, FR-36 (khoá `ads_*`), FR-40 (video có thưởng, Story 17.5) · **CR:** CR-4, CR-8 (phần quảng cáo)

### Epic 18: Nguồn quyền lợi Gói, mã ưu đãi và trang quản trị
Gói của Hộ đến từ mua, quà tặng hay mã ưu đãi, máy chủ quyết; người vận hành có trang quản trị trên bản web để xem thống kê sử dụng, tặng và thu hồi Premium, tạo mã ưu đãi, xử lý dấu hiệu gian lận, không bao giờ thấy sổ của ai. Gia đình Vuong dùng Premium miễn phí qua quà tặng trọn đời. Làm trước khi bật quảng cáo trên `prod`.
**FRs covered:** FR-33, FR-34 (phần máy chủ), FR-69, FR-70, FR-71 · **CR:** CR-2, CR-11

## Epic 1: Mở app, đăng nhập và đồng ý — trên Android lẫn web

Người trong nhà cài app Android hoặc mở bản web trên iPhone, đăng nhập bằng Google/email, đồng ý xử lý dữ liệu, chọn ngôn ngữ và cỡ chữ, và thấy app tiếng Việt với khung điều hướng đúng thiết kế. Epic này dựng khung dự án theo seed của spine; chưa có Hộ (Epic 2) và chưa có sổ (Epic 3).

**FRs:** FR-1, FR-21, FR-25 (chủ đề màu), FR-36, FR-43, FR-44, FR-45 · **CR:** CR-1 (đồng ý + bằng chứng) · **NFR:** NFR-3, NFR-6, NFR-8, NFR-10, NFR-11, NFR-L10N-1, NFR-L10N-2 · **Kiến trúc:** Seed, Stack, Conv, AD-1, AD-14, AD-15, AD-16, AD-17, AD-18, AD-24, chất lượng & CI · **UX-DR:** UX-DR1–UX-DR13, UX-DR29, UX-DR118–UX-DR123, UX-DR126, UX-DR140, UX-DR141, UX-DR144, UX-DR146, UX-DR173 (Ngôn ngữ, Hiển thị), UX-DR175, UX-DR295–UX-DR302, UX-DR312–UX-DR314, UX-DR317, UX-DR322, UX-DR341–UX-DR345, UX-DR391–UX-DR398
**UX-DR bổ sung (rà độ phủ):** UX-DR137 (K), UX-DR257, UX-DR273

### Story 1.1: Khung app Flutter chạy được trên Android và web

As a nhà phát triển OurMoney,
I want một khung app Flutter dựng đúng cây mã, Stack và quy tắc chất lượng của spine,
So that mọi story sau viết mã vào đúng chỗ và CI chặn lỗi ngay từ đầu.

**Acceptance Criteria:**

**Given** repo chưa có mã Flutter
**When** dựng khung
**Then** có app Flutter cho Android và web với cây `lib/app`, `lib/presentation`, `lib/domain` (gồm `money/`, `period/`, `reports/`, `ledger/`), `lib/data/firestore`, `lib/data/memory`, `lib/services` + `lib/services/impl`, `lib/l10n`, và thư mục `web/` đúng Structural Seed
**And** `applicationId` là `com.ourmoney.app` cho flavor `prod` và `com.ourmoney.app.dev` cho flavor `dev`; tên hiển thị tạm "OurMoney" lấy từ resource/ARB để đổi sau không chạm mã (Q1)
**And** phiên bản Flutter/Dart và các package ghim đúng bảng Stack (Riverpod + codegen, go_router, freezed, json_serializable, intl, decimal, uuid, very_good_analysis…); không dùng ChangeNotifier MVVM, không có thư mục `ui/` (AD-1)

**Given** khung đã dựng
**When** chạy `flutter run --flavor dev` và `--flavor prod` trên Android, và build web cho từng flavor
**Then** app mở một màn chờ có chữ lấy từ `app_vi.arb`, không có chuỗi viết cứng (Conv, NFR-L10N-1)

**Given** mã trong `presentation/` hoặc `domain/`
**When** chạy `flutter analyze` với `very_good_analysis`
**Then** không còn cảnh báo, và một kiểm tra import trong CI báo lỗi nếu file ngoài `data/` hoặc `services/impl/` import SDK Firebase (AD-1)

**Given** app khởi động
**When** có lỗi Flutter, lỗi `PlatformDispatcher` hoặc lỗi zone
**Then** lỗi đi qua một `ErrorReporter` duy nhất gắn ở gốc `app/`; việc gửi lỗi ra ngoài **tắt** mặc định cho tới khi có đồng ý báo lỗi (Story 1.6) (AD-17)

**Given** `domain/` và `app/`
**When** dựng lõi dùng chung
**Then** có `Result<T, Failure>` (sealed) với đủ loại `Failure` của Conv (cần mạng, không đủ quyền, không tìm thấy, xung đột, bị từ chối khi đồng bộ, dữ liệu không hợp lệ, cần đồng ý lại) và thông điệp lấy từ ARB theo loại; helper UUID v7 cho ID thường và UUID v5 cho các ID xác định của AD-7; có unit test (Conv, AD-7)

**Given** một pull request
**When** GitHub Actions chạy
**Then** CI chạy `dart format --set-exit-if-changed`, `flutter analyze`, `flutter test` (kể cả golden), `osv-scanner`; build AAB `--obfuscate --split-debug-info` và build web minify (source map giữ riêng) thành artifact
**And** job đẩy AAB lên Google Play có sẵn nhưng **tắt** cho tới khi Epic 5 xong (AD-16)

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

### Story 1.3: Hệ thiết kế OurMoney trong app (token sáng/tối)

As a Người dùng,
I want app dùng đúng màu, chữ, khoảng cách và hình dạng đã duyệt, ở cả chế độ sáng lẫn tối,
So that app dễ đọc, nhất quán và đúng tinh thần OurMoney.

**Acceptance Criteria:**

**Given** token trong frontmatter DESIGN.md
**When** dựng theme Material 3
**Then** có đủ 41 token màu sáng và 41 token `-dark`, 13 token typography, 13 token spacing, 6 token radius, 7 token elevation (kèm `-dark`); thành phần chỉ tham chiếu key gốc, chế độ tối tự resolve sang `-dark`; không suy ra màu tối bằng code (UX-DR1, UX-DR5, UX-DR8, UX-DR11, UX-DR12)
**And** một test so sánh tập key sáng và tập key `-dark` bằng nhau, và không có mã hex nào nằm ngoài file token

**Given** chữ tiếng Việt có dấu chồng
**When** hiển thị ở mọi cỡ chữ
**Then** dấu không bị cắt, chiều cao dòng theo token typography (UX-DR6)

**Given** Người dùng chưa chọn giao diện
**When** mở app
**Then** app theo chế độ sáng/tối của hệ thống; độ tương phản các cặp màu bắt buộc đạt ngưỡng ở DESIGN §Độ tương phản ở cả hai chế độ (UX-DR14–UX-DR18)

**Given** bất kỳ phần tử tương tác nào
**When** nhận tiêu điểm bàn phím
**Then** hiện `focus-ring` 2px trong + 2px ngoài theo token, đọc được cả trên nền jade (UX-DR29)
**And** vùng chạm ≥ 48dp trên Android/web điện thoại, ≥ 24×24 px với con trỏ trên desktop (UX-DR9, UX-DR317)

**Given** hệ thống bật giảm chuyển động
**When** chuyển màn, mở sheet hoặc nhấn
**Then** dùng mờ dần thay trượt, tắt hiệu ứng thu nhỏ khi nhấn (UX-DR13, UX-DR322)
**And** có golden test cho theme ở sáng, tối, cỡ chữ 100% và 200%

### Story 1.4: Khung điều hướng thích ứng theo kích thước màn hình

As a Người dùng,
I want thanh điều hướng dưới trên điện thoại và thanh bên trên máy tính,
So that tôi đi tới Trang chủ, Sổ, Báo cáo, Hộ dù đang dùng thiết bị nào.

**Acceptance Criteria:**

**Given** cửa sổ rộng < 840dp (compact < 600, medium 600–839)
**When** đã đăng nhập
**Then** có `top-app-bar` và `bottom-nav` 5 ô Trang chủ · Sổ · [+] · Báo cáo · Hộ theo token; ô [+] là `fab-record` (chưa mở form nào ở epic này); medium giới hạn nội dung 680 ở giữa (UX-DR119, UX-DR120, UX-DR391, UX-DR392)

**Given** cửa sổ rộng ≥ 840dp
**When** đã đăng nhập
**Then** có `sidebar-nav` theo thứ tự Home · Book · Reports · Money accounts · Funds · Categories · Household & members · Settings, cuối thanh là chỗ trạng thái đồng bộ và người dùng (UX-DR123, UX-DR393)

**Given** mỗi đích điều hướng
**When** chưa có dữ liệu (chưa có Hộ, chưa có sổ)
**Then** hiện trạng thái trống bằng `empty-state` với chữ từ ARB, không lỗi

**Given** đang ở một màn
**When** xoay máy hoặc đổi cỡ cửa sổ qua mốc 600/840
**Then** khung đổi theo lớp mới và giữ nguyên vị trí điều hướng và trạng thái màn (UX-DR394)
**And** màn con giữ bottom-nav với tab cha đang chọn; màn sửa toàn phần ẩn bottom-nav và có ✕ hoặc quay lại (UX-DR126)

**Given** bottom-nav ở cỡ chữ 200% và rộng 360px
**When** hiển thị
**Then** nhãn co tối đa 1.3×, không thay bằng chỉ biểu tượng, không tràn (UX-DR299)

### Story 1.5: Đăng nhập bằng Google hoặc email

As a người trong nhà,
I want đăng nhập bằng Google hoặc tạo tài khoản email,
So that tôi vào OurMoney trên bất kỳ thiết bị nào và thấy cùng dữ liệu.

**Acceptance Criteria:**

**Given** chưa đăng nhập
**When** mở app
**Then** thấy S1 với "Tiếp tục với Google" · "Đăng nhập bằng email" · "Tạo tài khoản bằng email" (FR-1, UX-DR140, UX-DR341)
**And** trên web, đăng nhập Google dùng popup, không redirect (AD-18)

**Given** đăng nhập email
**When** nhập sai email hoặc mật khẩu
**Then** báo "Email hoặc mật khẩu không đúng" (không nói phần nào sai); thử quá nhiều lần báo "Thử lại sau ít phút"; ô mật khẩu có nút hiện/ẩn, cho tự điền và dán (UX-DR342)

**Given** tạo tài khoản email
**When** nhập mật khẩu
**Then** yêu cầu mật khẩu hiện trước khi gõ (tối thiểu 8 ký tự [ASSUMPTION]); email đã có tài khoản → "Email này đã có tài khoản" kèm "Đăng nhập" / "Quên mật khẩu"; email xác minh được gửi nhưng không chặn dùng app (UX-DR343)

**Given** quên mật khẩu
**When** nhập email
**Then** luôn báo "Nếu email này có tài khoản, chúng tôi đã gửi link đặt lại", không lộ email có tồn tại hay không (UX-DR344)

**Given** mất mạng ở S1
**When** chọn một cách đăng nhập
**Then** báo "Cần mạng để đăng nhập" kèm "Thử lại"

**Given** đăng nhập thành công
**When** định tuyến
**Then** vào màn "Chưa có Hộ" tạm thời; Story 1.6 chèn S2 vào trước cho lần đăng nhập đầu, Epic 2 thay màn tạm bằng S3 (UX-DR345)
**And** cùng tài khoản đăng nhập trên Android và web cùng lúc đều vào được (FR-1)

**Given** đăng nhập trên web
**When** chọn "Máy dùng chung"
**Then** dữ liệu chỉ giữ trong bộ nhớ, không lưu cache bền và không ghi offline trên máy đó (AD-15)

### Story 1.6: Đồng ý xử lý dữ liệu và lưu bằng chứng

As a Người dùng mới,
I want đọc và đồng ý cách OurMoney xử lý dữ liệu nhạy cảm của tôi,
So that tôi biết dữ liệu dùng vào việc gì và OurMoney tuân thủ luật bảo vệ dữ liệu cá nhân.

**Acceptance Criteria:**

**Given** đăng nhập lần đầu
**When** vào S2
**Then** màn nêu rõ OurMoney xử lý dữ liệu nhạy cảm (lịch sử giao dịch, thông tin tài khoản), mục đích, nơi lưu ngoài Việt Nam, và link tới chính sách bảo mật; chưa đồng ý mục xử lý cốt lõi thì không vào app được (CR-1, UX-DR141)
**And** link chính sách lấy từ cấu hình; trang chính sách tối thiểu được đăng ở Epic 5 (D-2)

**Given** S2
**When** Người dùng chọn đồng ý
**Then** app gọi Command `recordConsent` và mỗi mục đích có một bản ghi riêng trong `consents/{id}` (chỉ máy chủ ghi): xử lý cốt lõi (bắt buộc), Analytics (tuỳ chọn), báo lỗi (tuỳ chọn), với `uid`, `purpose`, `policy_version`, `locale`, `accepted`, giờ máy chủ, nền tảng, phiên bản app (AD-24)
**And** Rules từ chối mọi ghi trực tiếp từ client vào `consents`, có test Rules

**Given** Người dùng chưa đồng ý Analytics hoặc báo lỗi
**When** dùng app
**Then** Analytics và báo lỗi không gửi gì ra ngoài, không thu Advertising ID; đồng ý rồi mới bật (AD-17)
**And** số liệu và báo lỗi gửi đi không chứa số tiền, ghi chú, tên Tài khoản tiền, Danh mục hay Quỹ (NFR-8, AD-15)

**Given** `policy_version` trên máy chủ tăng
**When** Người dùng mở app
**Then** use case ghi trả `Failure` "cần đồng ý lại" và app đưa Người dùng về S2 cho tới khi đồng ý lại (AD-24)

**Given** màn S2 bằng tiếng Việt hoặc tiếng Anh
**When** hiển thị
**Then** nội dung theo Ngôn ngữ giao diện, và bản tiếng Việt là bản có giá trị (CR-2)

### Story 1.7: Ngôn ngữ, định dạng số và ngày, cỡ chữ, giao diện sáng/tối

As a Người dùng,
I want chọn tiếng Việt hay tiếng Anh, cỡ chữ và giao diện sáng/tối,
So that app dễ đọc với tôi trên mọi thiết bị.

**Acceptance Criteria:**

**Given** mở app lần đầu
**When** ngôn ngữ thiết bị là tiếng Việt hoặc tiếng Anh
**Then** app dùng ngôn ngữ đó; ngôn ngữ thiết bị chưa hỗ trợ → tiếng Việt; chỗ tiếng Anh chưa dịch hiện tiếng Việt và mang mã `vi` trong semantics (FR-43, UX-DR312)

**Given** Cài đặt › Ngôn ngữ (S34)
**When** đổi ngôn ngữ
**Then** có hiệu lực ngay không cần đăng nhập lại, lưu ở `users/{uid}`, và thiết bị khác của Người dùng đổi theo khi đồng bộ (FR-43, Conv)

**Given** hàm định dạng trong `domain/money/` và `intl`
**When** hiển thị số tiền và ngày
**Then** tiếng Việt `20.000 ₫`, `24/11/2026`; tiếng Anh `₫20,000`, `Nov 24, 2026`; định dạng độc lập với tiền tệ của số tiền; tiền tệ có phần lẻ hiện đủ chữ số (`1.500,50 US$`) (FR-45)
**And** hàm đọc số tiền nhập vào hiểu dấu phân cách theo ngôn ngữ: VND coi cả `.` và `,` là phân cách hàng nghìn; USD/EUR dùng dấu thập phân theo ngôn ngữ, không vượt số chữ số lẻ chuẩn của tiền tệ; có unit test cho từng trường hợp ở FR-45 (FR-45)

**Given** chuỗi do Người dùng nhập (tên Hộ, tên sau này của Danh mục, Tài khoản tiền, ghi chú)
**When** đổi ngôn ngữ
**Then** chuỗi đó hiện nguyên văn, không đi qua ARB (FR-44)

**Given** Cài đặt › Hiển thị
**When** chỉnh "Cỡ chữ" 100–200% hoặc chọn Sáng / Tối / Theo hệ thống
**Then** cỡ chữ áp một lần ở gốc qua `textScaler` (app native mặc định theo hệ thống) và giao diện đổi ngay (NFR-11, AD-18, UX-DR301)
**And** mọi màn có ở epic này không vỡ ở cỡ chữ 200%, rộng 360px, và khi chữ dài hơn ~40% (NFR-L10N-2, UX-DR296, UX-DR299)

### Story 1.8: Đăng xuất sạch dữ liệu trên máy

As a Người dùng,
I want đăng xuất và biết dữ liệu trên máy được dọn,
So that máy dùng chung hay máy bán đi không còn dữ liệu tài chính của nhà tôi.

**Acceptance Criteria:**

**Given** đang đăng nhập
**When** chọn Cài đặt › Tài khoản › Đăng xuất (mobile) hoặc menu người dùng cuối sidebar (desktop)
**Then** hiện hộp thoại S36 xác nhận đăng xuất (UX-DR175)

**Given** Người dùng xác nhận
**When** đăng xuất
**Then** app dọn cache Firestore bằng `terminate` + `clearPersistence`, xoá token push của thiết bị, và quay về S1 (FR-1, AD-15)

**Given** cổng đếm thay đổi chờ đồng bộ (port trong `domain/`, ở epic này luôn trả 0)
**When** đăng xuất
**Then** hộp thoại dùng số đếm này để nêu số thay đổi chưa đồng bộ; khi số > 0 chỉ cho "Đồng bộ rồi đăng xuất" hoặc "Huỷ", không bao giờ âm thầm xoá (FR-1) — hành vi với outbox thật được kiểm ở Epic 3

### Story 1.9: Bản web cài được như app (PWA)

As a người dùng iPhone trong nhà,
I want mở OurMoney trên Safari và ghim lên màn hình chính như một app,
So that tôi dùng OurMoney hằng ngày dù chưa có app iOS.

**Acceptance Criteria:**

**Given** bản web trên Cloudflare Workers Static Assets
**When** mở trên Chrome Android, Safari iPhone hoặc trình duyệt máy tính
**Then** có web app manifest (tên, biểu tượng, màu theo token) và cài được như PWA; chạy độc lập, không cần điện thoại mở app hay cùng Wi-Fi (FR-21, AD-18)

**Given** service worker tự viết trong `web/`
**When** đã mở web một lần lúc có mạng
**Then** vỏ app được cache theo phiên bản build và mở được khi mất mạng; bản mới có hiệu lực ở lần mở sau (AD-18)

**Given** web khởi động
**When** người dùng trình đọc màn hình vào trang
**Then** cây semantics đã bật sẵn, không cần tìm nút "Enable accessibility" (AD-18, UX-DR302)
**And** trang reflow tới 320 CSS px không cuộn ngang (UX-DR300)

**Given** Safari iPhone, chưa thêm vào màn hình chính
**When** đăng nhập xong lần đầu
**Then** hiện S5 một lần: cách "Thêm vào màn hình chính" và vì sao (dữ liệu chưa đồng bộ có thể mất nếu 7 ngày không mở; nhắc ghi sổ chỉ chạy khi đã thêm); không hiện trên desktop hay Android (UX-DR144, UX-DR397)

### Story 1.10: Cấu hình từ xa và bắt buộc cập nhật

As a chủ sản phẩm,
I want bật/tắt tính năng, chỉnh giới hạn và đặt phiên bản app tối thiểu từ xa,
So that tôi chặn được bản app cũ có lỗi và điều khiển tính năng mà không phát hành lại.

**Acceptance Criteria:**

**Given** Remote Config của từng môi trường
**When** app khởi động
**Then** `FeatureFlags` đọc được các khoá `snake_case`: cờ tính năng, `min_app_version`, `backend_provider` (theo Hộ, mặc định `firestore`), giới hạn từng Gói (số Thành viên, số Quỹ chung, dung lượng ảnh, Lượt AI/ngày) và tần suất quảng cáo — giới hạn và quảng cáo chưa áp dụng ở P1 (FR-36, AD-14, Conv)
**And** có giá trị mặc định đóng gói sẵn để app chạy khi offline

**Given** document `config/app` trong Firestore
**When** khởi tạo môi trường
**Then** có trường `min_write_schema` mà Rules đọc được (Conv, AD-12)

**Given** phiên bản app thấp hơn `min_app_version`
**When** mở app
**Then** hiện S7 chặn toàn bộ app, kể cả xem [ASSUMPTION], có nút cập nhật (Android mở Google Play; web tải lại để lấy bản mới qua service worker) (FR-36, UX-DR146, AD-18)

### Story 1.11: Chủ đề màu deepBlue mặc định và bộ chọn chủ đề

As a Người dùng,
I want app mặc định dùng chủ đề navy deepBlue và tôi chọn được chủ đề màu khác trong Cài đặt,
So that app trông chuyên nghiệp, dễ chịu và hợp gu của tôi.

**Acceptance Criteria:**

**Given** `flex_color_scheme` 9.0.0 (ghim đúng phiên bản, dùng chung `material_ui`)
**When** dựng theme sáng và tối
**Then** `ThemeData` được tạo bằng `FlexThemeData.light`/`dark` từ `FlexScheme` của chủ đề đang chọn, mặc định `FlexScheme.deepBlue`; mọi tham số của `flex_color_scheme` (surface mode, blend level, sub-theme) nằm ở một chỗ trong `lib/presentation/theme/` và dùng chung cho mọi chủ đề; ngoại lệ duy nhất: sakura được chỉnh riêng `primary`/`on-primary` (và cặp container nếu cần), vẫn giữ tông hồng, chỉ đậm hoặc nhạt vừa đủ để đạt ngưỡng tương phản (quyết định của chủ sản phẩm, 05/12/2026); bo góc và viền theo token radius của DESIGN.md (FR-25, DESIGN §Chủ đề màu)
**And** các token mang nghĩa (Thu, Chi, Chuyển khoản, chờ đồng bộ, biểu đồ, lỗi) vẫn lấy từ file token, không đổi theo chủ đề; màu thương hiệu và màu nền lấy từ `ColorScheme` của chủ đề, không còn mã hex riêng

**Given** danh sách chủ đề app cho chọn
**When** chạy test độ tương phản
**Then** với mỗi chủ đề, ở cả sáng lẫn tối, mọi cặp bắt buộc ở DESIGN §Độ tương phản đều đạt ngưỡng, kể cả chữ Thu/Chi trên `surface` và `surface-container-lowest`; chủ đề không đạt thì không có trong danh sách (UX-DR14–UX-DR18)
**And** 5 chủ đề miễn phí (deepBlue, bigStone, money, indigoM3, sakura) bắt buộc phải đạt. Quyết định của chủ sản phẩm (05/12/2026), sau lần đo đầu với `levelSurfacesLowScaffold`, blend 4 (deepBlue tối `on-primary`/`primary` 3.48; bigStone tối `primary`/`surface-container-lowest` 4.29; sakura sáng 3.89 và 3.82, tối 3.73): chọn lại tham số dùng chung (surface mode, blend level, blendOnLevel) sao cho cả 5 đạt, ghi tham số đã chọn và bảng đo vào spec; sakura chỉnh màu riêng như AC trên. Không thay chủ đề khác vào danh sách miễn phí; chỉ dừng ở trạng thái blocked nếu sau hai cách này vẫn còn chủ đề miễn phí không đạt

**Given** Cài đặt › Hiển thị (S34)
**When** mở "Chủ đề màu"
**Then** thấy lưới chủ đề, mỗi ô có tên và mẫu màu ở chế độ đang dùng; deepBlue có nhãn "Mặc định"; chủ đề đang dùng có dấu chọn; 5 chủ đề miễn phí xếp đầu; tên và nhãn đi qua ARB (`vi`, `en`) (FR-25, FR-43)
**And** chọn một chủ đề miễn phí thì app đổi ngay, không tải lại, có chuyển màu mượt (tắt khi hệ thống bật giảm chuyển động, UX-DR13)

**Given** một chủ đề trả phí
**When** Người dùng chưa có quyền Gói trả phí
**Then** ô hiện khoá và nhãn "Premium · sắp có"; chạm vào mở sheet giải thích chủ đề này thuộc Gói trả phí, sẽ có sau; không có nút mua, không đổi chủ đề (FR-25, FR-33)
**And** quyền dùng chủ đề trả phí đi qua một port `ThemeEntitlement` trong `domain/`; ở P1–P2, adapter luôn trả "Miễn phí" vì chưa bán Gói; adapter P3 đọc `households/{hid}/server/plan` theo mô hình entitlement P3 (AD-5, AD-6, spine Deferred)

**Given** Người dùng đổi chủ đề
**When** lưu
**Then** lưu tên `FlexScheme` vào `users/{uid}.theme_scheme`; thiết bị khác của Người dùng đổi theo khi đồng bộ; không đổi chủ đề của Thành viên khác (AD-3, FR-25)
**And** Rules cho chính người dùng ghi field này với giá trị là chuỗi ngắn; có test Rules

**Given** `theme_scheme` là chủ đề trả phí mà Người dùng không còn quyền dùng, hoặc là tên app không biết (bản app khác, chủ đề đã bỏ)
**When** dựng theme
**Then** app hiện deepBlue nhưng không xoá lựa chọn đã lưu, để có quyền lại thì chủ đề cũ quay về

**Given** chế độ Sáng / Tối / Theo hệ thống (Story 1.7) và màu Thu/Chi (Story 13.1)
**When** đổi chủ đề
**Then** hai cài đặt này giữ nguyên và áp lên chủ đề mới

**Given** mọi màn hình đã có
**When** chạy golden
**Then** golden được sinh lại với deepBlue ở sáng, tối, cỡ chữ 100% và 200% (Windows và Linux); có thêm golden cho màn "Chủ đề màu" và sheet "Premium · sắp có"

## Epic 2: Một Hộ chung, đúng người đúng quyền

Minh tạo Hộ, mời Lan qua Zalo, Lan vào bằng iPhone; Vai trò được áp ở máy chủ; thay đổi của Hộ hiện trên máy kia trong vài giây và xem được khi mất mạng. Epic này dựng Security Rules theo Vai trò, sáu Command Hộ/Thành viên và `memberships` (nền cho Quỹ riêng ở Epic 6). Chưa có sổ (Epic 3); xoá Hộ và xoá tài khoản ở Epic 5.

**FRs:** FR-3, FR-4, FR-5, FR-6, FR-20 (đọc dữ liệu Hộ offline, chỉ báo trạng thái đồng bộ) · **NFR:** NFR-1, NFR-2, NFR-6 · **Kiến trúc:** AD-3 (`memberships`), AD-5, AD-6, AD-7, AD-15, AD-23, Đường dẫn Firestore · **Quyết định:** D-7 · **UX-DR:** UX-DR119, UX-DR121, UX-DR142, UX-DR143, UX-DR148, UX-DR159–UX-DR161, UX-DR251, UX-DR252, UX-DR258, UX-DR270, UX-DR271, UX-DR274, UX-DR379, UX-DR380, UX-DR383–UX-DR385; component `household-switcher`, `role-chip`, `offline-banner`, `confirm-dialog`, `bottom-sheet`, `snackbar`
**UX-DR bổ sung (rà độ phủ):** UX-DR134 (H), UX-DR269, UX-DR275

### Story 2.1: Tạo Hộ đầu tiên

As a Người dùng chưa có Hộ,
I want tạo Hộ với tên, ngày bắt đầu Kỳ và Tiền chính,
So that nhà tôi có một sổ chung để bắt đầu ghi.

**Acceptance Criteria:**

**Given** đã đăng nhập, đã đồng ý, chưa thuộc Hộ nào
**When** mở app
**Then** thấy S3 thay cho màn "Chưa có Hộ" tạm thời của Epic 1: nhập tên Hộ, ngày bắt đầu Kỳ (1–28, mặc định 1), Tiền chính (mặc định VND), và lối "Tôi có mã mời" (UX-DR142, FR-3)

**Given** S3 đã điền hợp lệ và có mạng
**When** bấm tạo
**Then** app gọi Command `createHousehold`; Command tạo `households/{hid}` (UUID v7 do app sinh), `members/{uid}` với `role = owner`, `status = active`, `membership_id` mới, `memberships/{membership_id}`, `settings/period` và `settings/currency`; Chủ hộ không tự phong qua ghi trực tiếp từ client (AD-5, AD-7, AD-23)
**And** Hộ mới có bộ Danh mục mặc định theo ngôn ngữ của người tạo Hộ — bộ mặc định của Money Manager bản tiếng Việt (hoặc tiếng Anh) kèm Danh mục "Phí" — lưu như dữ liệu thường, không dịch lại khi đổi ngôn ngữ (FR-3, FR-44, D-7)

**Given** mất mạng ở S3
**When** bấm tạo
**Then** báo "Cần mạng để tạo Hộ" kèm "Thử lại", không tạo gì (UX-DR252)

**Given** Hộ vừa tạo
**When** vào app
**Then** về Home của Hộ đó; thanh trên (compact/medium) hoặc đầu sidebar (expanded) hiện `household-switcher` với tên Hộ và `role-chip` "Chủ hộ"; Home ở trạng thái Hộ mới: Period card số 0 và empty-state "Chưa có Tài khoản tiền" (UX-DR119, UX-DR258)

**Given** Security Rules cho `households`, `members`, `memberships`, `settings`, `categories`
**When** chạy test Rules trên Emulator
**Then** chỉ Thành viên `active` của Hộ chưa bị xoá đọc được dữ liệu Hộ; người ngoài Hộ không đọc được gì; `members` (trừ trường tự ghi), `memberships` chỉ máy chủ ghi; `settings/*` chỉ Chủ hộ ghi (FR-5, AD-6)

### Story 2.2: Quyền theo Vai trò ở giao diện và máy chủ

As a Chủ hộ,
I want mỗi Thành viên chỉ làm được đúng việc của Vai trò mình,
So that con tôi xem được sổ mà không sửa được, và không ai vượt quyền kể cả khi can thiệp vào app.

**Acceptance Criteria:**

**Given** bảng quyền của FR-5 (Chủ hộ, Người ghi, Người ghi tạm khoá, Người xem × đọc sổ, ghi Giao dịch, quản lý Tài khoản tiền/Quỹ chung/Danh mục, tạo/sửa Quỹ riêng của mình, mời/xoá Thành viên, mua Gói)
**When** cài đặt chính sách quyền
**Then** có một hàm thuần trong `domain/household/` trả quyền theo Vai trò, có unit test phủ đủ 4 × 6 ô của bảng; Người ghi mặc định không quản lý Danh mục [ASSUMPTION] (FR-5)
**And** Vai trò chỉ đọc từ `members/{uid}.role`, không từ `owner_uid` (AD-6)

**Given** Người xem đang mở app
**When** xem bất kỳ màn nào
**Then** không có [+], nút ghi nhanh, hàng Mẫu, nút sửa/xoá/chọn nhiều; các nút này bị **ẩn**, không hiện mờ; bottom-nav còn 4 ô (UX-DR120, UX-DR274)

**Given** một client bị can thiệp gửi thao tác vượt quyền (ví dụ Người xem ghi `settings`, Người ghi sửa `members` của người khác)
**When** ghi lên Firestore hoặc gọi Command
**Then** Rules hoặc Command từ chối, và mỗi trường hợp có test Rules/test Command (FR-5, AD-6)

**Given** khuôn test Rules
**When** story sau thêm collection mới
**Then** có helper test dùng lại được để kiểm từng Vai trò trên collection đó (AD-6)

### Story 2.3: Mời Thành viên bằng link hoặc mã

As a Chủ hộ,
I want tạo Lời mời với Vai trò định sẵn và gửi qua Zalo hay bất kỳ kênh nào,
So that vợ, con tôi vào đúng Hộ với đúng quyền.

**Acceptance Criteria:**

**Given** tab Hộ (mobile)
**When** mở
**Then** thấy hub S20 theo thứ tự Thành viên & Lời mời · Cài đặt Hộ · Tài khoản tiền · Quỹ · Danh mục · Mẫu giao dịch · Giao dịch định kỳ · Thùng rác · Cài đặt, chỉ hiện mục đã có màn (UX-DR121, UX-DR159); desktop vào qua sidebar "Household & members"

**Given** Chủ hộ ở S21
**When** bấm "Tạo Lời mời", chọn Vai trò (Người ghi hoặc Người xem)
**Then** tạo `invites/{id}` với mã ngẫu nhiên ≥ 128 bit, hạn 7 ngày [ASSUMPTION], dùng một lần; hiện link + mã và mở bảng chia sẻ của hệ thống (FR-4, AD-5, UX-DR160)

**Given** danh sách Lời mời đang chờ ở S21
**When** Chủ hộ bấm "Thu hồi" một Lời mời chưa dùng
**Then** Lời mời hết hiệu lực ngay; danh sách hiện hạn còn lại của từng Lời mời (FR-4)

**Given** Người ghi hoặc Người xem mở S21
**When** xem
**Then** thấy danh sách Thành viên nhưng không có nút tạo Lời mời, thu hồi hay quản lý Thành viên (UX-DR160)

**Given** Rules cho `invites`
**When** test trên Emulator
**Then** chỉ Chủ hộ tạo, đọc, thu hồi được Lời mời của Hộ mình; giới hạn Gói khi mời chưa áp ở P1 (FR-4, FR-36)

### Story 2.4: Nhận Lời mời và vào Hộ

As a người được mời,
I want bấm link mời trên điện thoại và vào ngay Hộ của nhà mình,
So that tôi bắt đầu dùng sổ chung mà không phải cài gì thêm trên iPhone.

**Acceptance Criteria:**

**Given** link mời mở trên Safari iPhone hoặc Android
**When** chưa đăng nhập
**Then** bản web (hoặc app Android nếu đã cài) mở, đi qua S1 → S2 lần đầu → S4, giữ nguyên link mời suốt luồng (UX-DR143, UX-DR345, UJ-1)

**Given** S4 với Lời mời hợp lệ và có mạng
**When** xác nhận vào Hộ
**Then** Command `redeemInvite` kiểm tra hạn, số lần thử, đánh dấu Lời mời đã dùng, tạo `members/{uid}` với Vai trò định sẵn và `membership_id` mới, `memberships/{membership_id}`; người mới thấy ngay Home của Hộ (FR-4, AD-23)
**And** trên Safari iPhone, sau khi vào Hộ hiện S5 nếu chưa hiện lần nào (UX-DR144)

**Given** Lời mời hết hạn, đã dùng hoặc bị thu hồi
**When** mở S4
**Then** nêu đúng lý do và "Hỏi Chủ hộ gửi Lời mời mới"; mã gõ sai → "Mã không đúng hoặc đã hết hạn" và cho nhập lại; thử sai quá số lần bị chặn tạm thời (UX-DR143, AD-5)

**Given** mất mạng ở S4
**When** xác nhận
**Then** báo "Cần mạng để nhận Lời mời" kèm "Thử lại", link mời được giữ để mở lại sau (UX-DR252)

**Given** người đã là Thành viên `active` của Hộ
**When** dùng lại một Lời mời của chính Hộ đó
**Then** không tạo Thành viên thứ hai; báo đã ở trong Hộ

### Story 2.5: Thuộc nhiều Hộ và chuyển qua lại

As a Người dùng,
I want thuộc nhiều Hộ (nhà mình, nhà bố mẹ) và chuyển nhanh giữa chúng,
So that mỗi lúc tôi chỉ thấy đúng sổ của một Hộ.

**Acceptance Criteria:**

**Given** Người dùng thuộc từ 2 Hộ
**When** mở `household-switcher` (S9)
**Then** thấy danh sách Hộ kèm Vai trò của mình ở từng Hộ; cuối danh sách có "Tạo Hộ mới" (→ S3) và "Tham gia bằng mã" (→ nhập mã → S4) (UX-DR148, FR-3)

**Given** chọn một Hộ khác
**When** chuyển
**Then** toàn app đổi sang Hộ đó, chỉ một Hộ hiện tại; Vai trò, chip và quyền giao diện đổi theo Hộ mới (FR-3)

**Given** mở lại app
**When** đã có Hộ
**Then** vào Home của Hộ dùng gần nhất (UX-DR345)

### Story 2.6: Đổi Vai trò và chuyển quyền Chủ hộ

As a Chủ hộ,
I want đổi Vai trò của Thành viên và chuyển quyền Chủ hộ cho người khác,
So that quyền trong nhà theo đúng thực tế.

**Acceptance Criteria:**

**Given** Chủ hộ mở S22 của một Thành viên
**When** đổi Vai trò (Người ghi ↔ Người xem)
**Then** hộp thoại nêu hậu quả; xác nhận thì Command `changeRole` đổi `members/{uid}.role` và ghi `audit_log` (FR-6, AD-5, UX-DR379)

**Given** Thành viên bị đổi Vai trò đang mở app
**When** thay đổi đồng bộ tới
**Then** giao diện đổi ngay (nút xuất hiện/biến mất, chip đổi), snackbar "Vai trò của bạn giờ là <Vai trò>"; form đang mở ở lại với dải "Bạn không còn quyền ghi — không lưu được", nút Lưu tắt, nội dung giữ tới khi người dùng đóng (UX-DR271)

**Given** Chủ hộ chọn "Chuyển quyền Chủ hộ" cho một Thành viên
**When** xác nhận
**Then** Command `transferOwnership` đổi Vai trò cả hai trong một giao dịch: người nhận thành Chủ hộ, Chủ hộ cũ thành Người ghi [ASSUMPTION]; `households/{hid}.owner_uid` cập nhật bản sao (FR-6, AD-5, UX-DR379)
**And** hai lần chuyển quyền gửi gần như cùng lúc từ hai máy không bao giờ tạo ra hai Chủ hộ; có test cho trường hợp này (AD-5)

### Story 2.7: Xoá Thành viên và rời Hộ

As a Chủ hộ hoặc Thành viên,
I want xoá một Thành viên khỏi Hộ, hoặc tự rời Hộ,
So that sổ chung chỉ còn những người đang thực sự dùng chung.

**Acceptance Criteria:**

**Given** Chủ hộ ở S22
**When** xoá một Thành viên và xác nhận
**Then** Command `removeMember` đặt `status = removed`, kết thúc membership, **xoá hẳn** vùng `private/{membership_id}` của người đó, ghi `audit_log`; Giao dịch người đó đã tạo vẫn giữ và vẫn hiện tên Người tạo (`display_name` giữ lại) (FR-6, AD-3, AD-23)

**Given** Thành viên không phải Chủ hộ ở cuối S21
**When** chọn "Rời Hộ"
**Then** màn xác nhận nhắc Quỹ riêng của mình sẽ bị **xoá hẳn**, không ai xem hay khôi phục được kể cả chính mình (theo PRD FR-6/AD-3, thay câu "lưu trữ ẩn danh" của EXPERIENCE); xác nhận thì Command `leaveHousehold` xử lý như `removeMember` (FR-6, UX-DR380)

**Given** Chủ hộ còn Thành viên khác
**When** chọn "Rời Hộ"
**Then** phải chọn Chủ hộ mới trước (qua `transferOwnership`) rồi mới rời được (FR-6, UX-DR380)
**And** khi Hộ chỉ còn một người, nút "Rời Hộ" không có; xoá Hộ làm ở Epic 5

**Given** người bị xoá hoặc vừa rời Hộ đang mở app trên máy khác
**When** lần đồng bộ kế tiếp tới
**Then** hiện "Bạn không còn trong Hộ <tên>"; sau xác nhận, dữ liệu Hộ đó bị dọn khỏi máy và app chuyển sang Hộ khác hoặc S3 (UX-DR270, AD-15)
**And** người đó vào lại bằng Lời mời mới thì có `membership_id` mới; dữ liệu Quỹ riêng cũ không quay lại (AD-23)

**Given** Rules sau khi membership kết thúc
**When** người cũ đọc/ghi dữ liệu Hộ
**Then** bị từ chối; có test Rules (AD-6)

### Story 2.8: Dữ liệu Hộ đồng bộ nhanh và xem được khi mất mạng

As a Thành viên,
I want thấy ngay thay đổi người khác làm trong Hộ, và vẫn mở được app khi mất mạng,
So that cả nhà nhìn cùng một trạng thái mà không phải kéo làm mới.

**Acceptance Criteria:**

**Given** hai thiết bị của hai Thành viên cùng có mạng
**When** Chủ hộ đổi Vai trò, tạo Lời mời hoặc một Thành viên mới vào Hộ
**Then** thiết bị kia thấy thay đổi trong ≤ 5 giây ở 95% lần đo trên môi trường `dev`, không cần kéo làm mới, không có thông báo trong app (NFR-2, UX-DR383)

**Given** đã mở Hộ ít nhất một lần lúc có mạng
**When** mất mạng và mở lại app
**Then** vẫn vào được Hộ, thấy danh sách Thành viên, Danh mục và cài đặt Hộ từ bộ nhớ máy (FR-20, NFR-1, UX-DR251)
**And** thao tác cần mạng (tạo Hộ, Lời mời, đổi Vai trò…) báo "Cần mạng" thay vì treo (AD-5)

**Given** mất mạng ở bất kỳ màn nào
**When** trạng thái mạng đổi
**Then** `offline-banner` hiện khi mất mạng và tự ẩn khi có lại, thông báo trình đọc màn hình một lần mỗi lần đổi (UX-DR385)
**And** chỗ trạng thái đồng bộ cuối sidebar và đầu Home có sẵn, đọc từ cổng đếm thay đổi chờ đồng bộ (ở epic này luôn 0 nên ẩn); không bao giờ hiện câu "đã cập nhật tất cả" (UX-DR384)

## Epic 3: Ghi sổ hằng ngày, kể cả khi mất mạng

Mở đầu bằng lõi ghi: domain tiền/ngày, hình dạng Giao dịch, `LedgerWriter` + outbox + đồng bộ sổ, với lớp dữ liệu sẵn cho Quỹ riêng. Rồi Chủ hộ tạo Tài khoản tiền, Quỹ chung, Danh mục; Chủ hộ và Người ghi ghi Thu/Chi/Chuyển khoản (phí, số âm) kể cả dưới hầm không sóng, ghi nhanh bằng Mẫu, xem Sổ theo Ngày có dấu chờ đồng bộ và Lịch sử sửa. UJ-2 đủ bước PIN trên web khi xong Epic 12.

**FRs:** FR-7, FR-8, FR-12, FR-13 (Quỹ chung + lớp dữ liệu Quỹ riêng), FR-14, FR-15, FR-16, FR-20 (ghi), FR-25 (Sổ Ngày cơ bản) · **NFR:** NFR-1, NFR-2, NFR-5, NFR-11, NFR-12 · **Kiến trúc:** AD-2, AD-3, AD-4, AD-7–AD-12, AD-14, AD-15, AD-18, AD-20, AD-21 · **UX-DR:** UX-DR23–UX-DR27 (hiển thị số tiền), UX-DR124, UX-DR149–UX-DR153, UX-DR163–UX-DR165, UX-DR167–UX-DR170, UX-DR172, UX-DR180–UX-DR208 (phần dùng ở đây), UX-DR214–UX-DR228, UX-DR250, UX-DR253, UX-DR255, UX-DR256, UX-DR258, UX-DR277, UX-DR280, UX-DR297, UX-DR303–UX-DR306, UX-DR310, UX-DR313–UX-DR316, UX-DR355, UX-DR369–UX-DR371, UX-DR373, UX-DR375, UX-DR382, UX-DR384, UX-DR388–UX-DR390; component `amount-input`, `keypad-key`, `keypad-key-operator`, `type-selector`, `text-field`, `field-error`, `date-time-field`, `note-suggestion`, `picker-sheet`, `collapsible-field`, `input-chip`, `swap-button`, `transaction-row`, `day-group-header`, `pending-pill`, `row-tag`, `transfer-tag`, `summary-card`, `quick-record-button`, `template-chip`, `account-card`, `account-group-header`, `book-table`, `record-form-panel`
**UX-DR bổ sung (rà độ phủ):** UX-DR60, UX-DR128 (B), UX-DR133 (G), UX-DR229–UX-DR233, UX-DR235, UX-DR236, UX-DR240, UX-DR259, UX-DR263, UX-DR266, UX-DR278, UX-DR281, UX-DR401, UX-DR402, UX-DR415 (Story 3.18) · **Kiến trúc bổ sung:** AD-27

### Story 3.1: Lõi domain tiền, ngày và Giao dịch

As a nhà phát triển OurMoney,
I want một lõi domain thuần Dart cho tiền, ngày, Kỳ và hình dạng Giao dịch,
So that mọi số dư, tổng và báo cáo về sau tính đúng tới đồng và giống nhau ở mọi nơi.

**Acceptance Criteria:**

**Given** `domain/money/`
**When** biểu diễn số tiền
**Then** số tiền là số nguyên có dấu theo đơn vị nhỏ nhất kèm mã ISO 4217, số chữ số lẻ là thuộc tính của tiền tệ; không có `double` ở bất kỳ đâu trong domain (có kiểm tra lint/test); tỷ giá là chuỗi thập phân (AD-10)
**And** quy đổi chỉ qua một hàm, làm tròn half-even tự viết, có unit test cho làm tròn nửa và cho tiền tệ 0/2 chữ số lẻ (AD-10)

**Given** `domain/period/`
**When** tính ngày, tuần, Kỳ
**Then** chỉ dùng `occurred_on` (`YYYY-MM-DD`); `occurred_at` (UTC) chỉ để sắp xếp; Kỳ tính từ ngày bắt đầu Kỳ của Hộ (1–28, FR-23), ngày đầu tuần mặc định Thứ Hai [ASSUMPTION]; có unit test (AD-9, NFR-12)

**Given** entity Giao dịch (freezed, sealed)
**When** định nghĩa
**Then** `kind` chỉ có `income | expense | transfer`; hai phía Tài khoản tiền dùng `AccountRef = Owned(accountId) | PrivateFundOf(membershipId)`; Chuyển khoản không có `category_id`; không có trường Quỹ; `origin` (thường, điều chỉnh, phí, định kỳ, sao chép, nhập) và liên kết `fee_of` không phải `kind`; Tag là mảng chuỗi (AD-4, AD-8)
**And** Tài khoản tiền có `visibility: shared | private(membershipId)` (AD-4)

**Given** danh sách entity bất kỳ
**When** hỏi Giao dịch có hiện không và góp gì vào số dư
**Then** mọi câu trả lời đến từ một cặp hàm `ledgerVisibility` / `balanceContribution` (gồm quy tắc Tài khoản tiền đã xoá, phí, số âm); số dư = số dư ban đầu + Thu − Chi ± Chuyển khoản, không bao giờ được lưu (AD-11, FR-7)
**And** entity và use case dùng `Result<T, Failure>` và helper UUID của Story 1.1; không định nghĩa lại (Conv, AD-7)

### Story 3.2: Cổng ghi duy nhất `LedgerWriter` và giao thức ghi

As a nhà phát triển OurMoney,
I want mọi lần ghi sổ đi qua một cổng duy nhất có giao thức ghi được Rules kiểm,
So that sổ không bao giờ hỏng vì một tính năng ghi sai cách, và Quỹ riêng sau này không phải viết lại cổng ghi.

**Acceptance Criteria:**

**Given** port `LedgerWriter` trong `domain/ledger/` và adapter ở `data/firestore/ledger_writer/`
**When** một use case ghi
**Then** chỉ adapter này dựng DTO cho collection sổ; mỗi collection đúng một DTO, giữ lại trường lạ khi ghi trả (AD-20, Conv)
**And** mỗi lần ghi mang `write_op`, `edited_at`, `updated_by`, `schema_version`, `server_updated_at = serverTimestamp()` (AD-12)

**Given** `AccountRef` là `PrivateFundOf` hoặc Tài khoản tiền có `visibility = private`
**When** `LedgerWriter` ghi
**Then** nó chọn vùng `households/{hid}/private/{membership_id}/…` hoặc sổ chung và đặt bí danh `pf:{membership_id}` theo AD-3/AD-4; màn hình không tự ghép đường dẫn; Rules của vùng riêng chỉ cho người giữ membership `active` đọc/ghi, kể cả Chủ hộ không ngoại lệ — có test Rules dù chưa có màn Quỹ riêng (AD-3, AD-4, AD-6)

**Given** Rules cho collection sổ
**When** chạy test Emulator
**Then** Rules bắt `server_updated_at == request.time`; `create` chỉ khi chưa có, thao tác khác chỉ khi đã có; tạo trùng ID xác định bị từ chối và `LedgerWriter` coi là thành công; `id`, `created_by`, `created_at`, `kind` bất biến; `schema_version` không lùi và ≥ `config/app.min_write_schema`; `update` chỉ khi `edited_at` mới hơn và ≤ `request.time` + 5 phút; chỉ xoá mềm; `restore` trong 30 ngày (AD-12)

**Given** một thao tác gồm bản ghi chính và bản ghi đi kèm
**When** chia batch
**Then** chia theo giới hạn ≤ 20 lần `get`/`exists` của Rules, không bao giờ tách bản ghi chính khỏi bản ghi đi kèm (AD-12, AD-20)
**And** mỗi batch mang `write_id` (UUID v7) trên mọi document; mục Lịch sử sửa có ID UUID v5 `(primary_id, history:{write_id})`; Rules nhận `update`/`delete`/`restore` gửi lại khi `write_id` và `edited_at` trùng bản đang lưu, có test Rules cho gửi đôi (AD-7, AD-12)
**And** cùng bộ contract test chạy trên adapter `memory/` và trên Firestore Emulator (AD-14)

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

### Story 3.4: Tài khoản tiền và nhóm

As a Chủ hộ,
I want tạo Tài khoản tiền tiền mặt, ngân hàng, thẻ ghi nợ, ví điện tử, xếp vào nhóm như Money Manager,
So that sổ có đủ nơi tiền của nhà tôi đang nằm.

**Acceptance Criteria:**

**Given** Chủ hộ ở S24 (Hộ › Tài khoản tiền; desktop: Money accounts)
**When** bấm tạo
**Then** S25 cho chọn loại trước (tiền mặt, ngân hàng, thẻ ghi nợ, ví điện tử; các loại khác ở Epic 7), rồi nhập tên, tiền tệ (mặc định Tiền chính), số dư ban đầu, nhóm (mặc định theo loại), "Tính vào tổng" (mặc định bật); thẻ ghi nợ phải gắn một tài khoản ngân hàng liên kết (FR-7, UX-DR164, UX-DR370)
**And** Rules: chỉ Chủ hộ tạo/sửa Tài khoản tiền chung; có test cho từng Vai trò (FR-5)

**Given** S24
**When** xem
**Then** Tài khoản tiền theo nhóm với `account-group-header` (tổng nhóm, âm hiện `−`) và `account-card` (tên, loại, Số dư); tổng các tài khoản "Tính vào tổng"; mỗi Người dùng thu gọn/mở từng nhóm riêng trên máy mình; Chủ hộ tạo, đổi tên nhóm, chuyển tài khoản giữa nhóm, sắp xếp thứ tự tài khoản và nhóm — mọi Thành viên thấy cùng thứ tự (FR-7, UX-DR208, UX-DR369)

**Given** Chi bằng thẻ ghi nợ
**When** tính Số dư
**Then** Số dư tài khoản liên kết giảm, Giao dịch vẫn mang tên thẻ để lọc (theo Money Manager; kiểm bằng test của `balanceContribution`) [ASSUMPTION: kiểm tra trên máy đang dùng MM] (FR-7)

**Given** Chủ hộ ẩn một Tài khoản tiền
**When** ghi Giao dịch mới
**Then** tài khoản không có trong bộ chọn; Giao dịch cũ giữ nguyên; S24 có nhóm thu gọn "Đã ẩn (N)" để bỏ ẩn (FR-7, UX-DR277)

**Given** Home
**When** đã có Tài khoản tiền
**Then** khối "Số dư" hiện Số dư theo nhóm và tổng; Hộ chưa có tài khoản thì empty-state "Chưa có Tài khoản tiền" + "Tạo Tài khoản tiền" (Chủ hộ) hoặc "Chủ hộ chưa tạo Tài khoản tiền" (người khác) (UX-DR124, UX-DR258)

### Story 3.5: Quỹ chung

As a Chủ hộ,
I want tạo Quỹ chung như "Quỹ chi tiêu nhà" là một Tài khoản tiền loại Quỹ,
So that cả nhà thấy số dư thật của từng quỹ và ghi chi thẳng từ quỹ.

**Acceptance Criteria:**

**Given** Chủ hộ ở S29 (Hộ › Quỹ; desktop: Funds)
**When** bấm "Tạo Quỹ"
**Then** S25 mở với loại = Quỹ, phạm vi Chung; Quỹ mới mặc định thuộc nhóm "Quỹ" và có mọi thuộc tính của Tài khoản tiền (tiền tệ, nhóm, thứ tự, Tính vào tổng, ẩn) (FR-13, UX-DR168, UX-DR377)
**And** lựa chọn phạm vi Riêng chưa có ở epic này (Epic 6)

**Given** Quỹ chung đã tạo
**When** ghi Giao dịch
**Then** Quỹ có trong bộ chọn Tài khoản tiền đúng nhóm; Giao dịch không có trường Quỹ — báo cáo, lọc theo Quỹ là theo Tài khoản tiền (FR-13, AD-8)

**Given** Chủ hộ lưu trữ một Quỹ chung
**When** ghi Giao dịch mới
**Then** không ghi được vào, ra hay trong Quỹ đó; Giao dịch cũ giữ nguyên; S29 có nhóm "Đã lưu trữ (N)" để bỏ lưu trữ (FR-13, UX-DR277)

**Given** S29 trống
**When** mở
**Then** "Chưa có Quỹ" + "Tạo Quỹ" cho Chủ hộ (UX-DR168)

### Story 3.6: Danh mục hai cấp

As a Chủ hộ,
I want sửa bộ Danh mục Thu/Chi hai cấp của Hộ,
So that cách phân loại chi tiêu hợp với nhà tôi.

**Acceptance Criteria:**

**Given** Chủ hộ ở S30 (Hộ › Danh mục)
**When** quản lý
**Then** tạo, sửa, ẩn Danh mục cha/con cho Thu và Chi; chế độ "Sắp xếp" có kéo thả và nút Lên/Xuống thay cho kéo (FR-12, UX-DR169, UX-DR318)
**And** Người ghi và Người xem xem được nhưng không có nút quản lý; Rules chỉ cho Chủ hộ ghi `categories`, có test (FR-5)

**Given** Danh mục bị ẩn
**When** ghi Giao dịch mới
**Then** không có trong bộ chọn; Giao dịch cũ vẫn giữ tên và vẫn tính trong báo cáo (FR-12)

**Given** S23 Cài đặt Hộ › "Danh mục con" (Chủ hộ; mặc định bật; cài đặt của Hộ, không phải của máy)
**When** tắt
**Then** bộ chọn khi ghi chỉ còn cấp cha; Giao dịch cũ gắn Danh mục con giữ nguyên (FR-12, UX-DR162)

### Story 3.7: Ô số tiền và bàn phím số

As a người ghi sổ,
I want gõ số tiền nhanh, có phím `000` và tự cộng trừ nhân chia,
So that tôi ghi `350000+42000` và thấy ngay 392.000 ₫ mà không cần máy tính.

**Acceptance Criteria:**

**Given** `amount-input` với bàn phím số riêng (`keypad-key`, `keypad-key-operator`)
**When** gõ `350000+42000`
**Then** ô hiện biểu thức và dòng kết quả "= 392.000 ₫"; hỗ trợ `+ − × ÷`, phím `000`, xoá; giữ phần lẻ theo tiền tệ của Tài khoản tiền; hiểu dấu phân cách theo FR-45 (FR-16, FR-45, UJ-2)

**Given** gõ `−` ở đầu ô trên tab Thu hoặc Chi
**When** hiện kết quả
**Then** dòng kết quả "= −25.000 ₫" và cho lưu số âm (theo Money Manager) (FR-14, UX-DR355)

**Given** số tiền hiển thị ở mọi nơi
**When** định dạng
**Then** dùng chữ số bằng chiều rộng, dấu trừ U+2212, màu chữ Thu/Chi theo token kèm dấu `+`/`−` (không chỉ dựa vào màu); nhãn đọc dựng từ giá trị ("Chi 392.000 đồng") theo bảng nhãn đọc vi/en (UX-DR23–UX-DR27, UX-DR303, UX-DR304, UX-DR319)
**And** mỗi phím có nhãn đọc ("cộng", "trừ", "nhân", "chia", "ba số không", "xoá") (UX-DR305)

**Given** cỡ chữ 200% hoặc máy xoay ngang
**When** bàn phím mở
**Then** vùng trên thanh Lưu cuộn được, phím giãn chiều cao, không chữ số nào bị cắt; ở ngang bàn phím nằm bên phải (UX-DR214, UX-DR297)
**And** có widget test và golden test cho `amount-input` và bàn phím

### Story 3.8: Ghi Thu và Chi

As a Chủ hộ hoặc Người ghi,
I want ghi một khoản Thu hay Chi với Danh mục, Tài khoản tiền, ngày giờ, ghi chú, Tag,
So that mọi khoản tiền của nhà vào sổ chung trong vài giây, kể cả khi mất mạng.

**Acceptance Criteria:**

**Given** bấm [+] (`fab-record`) hoặc nút ghi nhanh Chi/Thu ở Home
**When** S11 mở
**Then** compact/medium là màn toàn phần có thanh Lưu dính đáy, không bottom-nav; expanded là `record-form-panel`; tab đúng loại, ngày giờ = bây giờ, Tài khoản tiền = lần dùng gần nhất [ASSUMPTION] (UX-DR184, UX-DR194, UX-DR214)
**And** thứ tự trường: số tiền → Danh mục → Tài khoản tiền → Ngày giờ → Ghi chú (+ chip Tag) → trường điều kiện; mỗi trường có nhãn hiện cố định; thứ tự tiêu điểm theo đúng thứ tự này (UX-DR216, UX-DR314)

**Given** chọn Danh mục và Tài khoản tiền
**When** mở `picker-sheet`
**Then** Danh mục: lưới cha → danh sách con có hàng "Chỉ <cha>", không có Danh mục đã ẩn; Tài khoản tiền: theo nhóm, mỗi hàng tên + Số dư, không có tài khoản đã ẩn/lưu trữ/xoá; ngày giờ có ‹ › lùi/tiến một ngày (UX-DR217, UX-DR218, UX-DR219)
**And** đổi loại Chi ↔ Thu giữ số tiền, ngày, ghi chú; xoá Danh mục nếu không hợp loại (UX-DR215)

**Given** form hợp lệ
**When** bấm "Lưu · 392.000 ₫"
**Then** use case ghi qua `LedgerWriter` với Người tạo; form đóng, tiêu điểm về nút đã mở form, snackbar + thông báo trạng thái ("Đã lưu Chi 392.000 đồng"; offline: "Đã lưu trên máy này. Sẽ đồng bộ khi có mạng.") (FR-14, UX-DR224, UX-DR250, UX-DR310, UX-DR315)
**And** offline chỉ có `offline-banner` trung tính, nút Lưu vẫn bật (UX-DR227)

**Given** form đang có dữ liệu
**When** Back / Esc / ✕
**Then** `confirm-dialog` "Bỏ Giao dịch này?" (Bỏ / Tiếp tục sửa); Esc đóng lớp trong cùng trước (UX-DR225)
**And** form đang mở được giữ thành bản nháp khi app khoá, chuyển app, web tải lại hoặc Android dừng app; mở lại khôi phục với dòng "Đã khôi phục bản nháp chưa lưu"; bản nháp xoá khi Lưu, Bỏ hoặc Đăng xuất (UX-DR226)

**Given** Hộ chưa có Tài khoản tiền
**When** mở S11
**Then** bộ chọn trống có "Tạo Tài khoản tiền" (Chủ hộ) hoặc giải thích chờ Chủ hộ (người khác) (UX-DR228, UX-DR258)
**And** Rules: chỉ Chủ hộ, Người ghi ghi được `transactions`; Người xem bị từ chối; có test (FR-5)

### Story 3.9: Chuyển khoản nội bộ và phí

As a Chủ hộ hoặc Người ghi,
I want ghi một Chuyển khoản giữa hai Tài khoản tiền (kể cả nạp, rút Quỹ) kèm phí,
So that tổng Thu/Chi không bị sai và phí ngân hàng vẫn được tính là Chi.

**Acceptance Criteria:**

**Given** S11 tab Chuyển khoản
**When** nhập
**Then** thứ tự: số tiền → Nguồn → ⇄ → Đích → Ngày giờ → Ghi chú → Phí; không có Danh mục; nút ⇄ (`swap-button`) đổi chiều bằng một chạm; ở Đích, tài khoản đang là Nguồn hiện nhưng tắt và đọc lý do "Đang là Nguồn" (FR-14, UX-DR216, UX-DR218)

**Given** nhập phí 3.300 ₫ (ô số tiền thường, "Danh mục phí" mặc định "Phí", đổi được, chú thích "Ghi là khoản Chi của <Nguồn>")
**When** lưu
**Then** `LedgerWriter` ghi Chuyển khoản và khoản Chi phí (`fee_of` = ID Chuyển khoản, UUID v5) trong cùng batch; Nguồn giảm số tiền + phí, Đích tăng đúng số tiền; phí là Chi của Nguồn kể cả khi Nguồn là Quỹ (FR-14, AD-7, AD-8, UX-DR223)

**Given** sửa hoặc xoá Chuyển khoản có phí
**When** lưu
**Then** khoản phí đi theo trong cùng batch (FR-14, AD-8)

**Given** tổng Thu, Chi ở mọi nơi
**When** tính
**Then** Chuyển khoản không vào tổng Thu hay Chi (ngoại lệ FR-50 ở Epic 7); `summary-card` ghi phạm vi "Không gồm Chuyển khoản nội bộ" (FR-14, UX-DR189)

### Story 3.10: Sổ theo Ngày và chi tiết Giao dịch

As a Thành viên,
I want xem sổ nhóm theo ngày và mở chi tiết từng Giao dịch,
So that tôi thấy ngay khoản vừa ghi (kể cả dấu chờ đồng bộ) và biết cả nhà đã chi những gì.

**Acceptance Criteria:**

**Given** tab Sổ trên compact/medium
**When** mở
**Then** cách xem Ngày (S13): `day-group-header` với Thu/Chi của ngày có dấu, rồi các `transaction-row` (dòng 1 Danh mục hoặc "Nguồn → Đích" + tag + số tiền có dấu; dòng 2 ghi chú; dòng 3 Tài khoản tiền · Người tạo · giờ); tổng Thu, Chi, Còn lại của Kỳ hiện tại bằng Tiền chính; danh sách dùng builder (FR-25, UX-DR152, UX-DR191, UX-DR205)
**And** mỗi dòng đọc thành một câu theo UX-DR306; lần đầu tải dùng skeleton, không spinner toàn màn (UX-DR256)

**Given** Book trên expanded
**When** mở
**Then** `book-table` (S14) với các cột Giao dịch, cột số tiền dính khi cuộn ngang, điều hướng bàn phím; lọc nhiều điều kiện thêm ở Epic 4 (UX-DR153, UX-DR300)

**Given** Giao dịch vừa ghi trên máy này chưa đồng bộ
**When** xem Sổ, Home hoặc bảng
**Then** dòng có `pending-pill` (chữ + biểu tượng tĩnh) chỉ trên máy người ghi; pill biến mất khi đồng bộ xong, không hoạt ảnh (FR-20, UX-DR192, UX-DR253)
**And** máy khác thấy Giao dịch trong ≤ 5 giây khi cả hai có mạng (NFR-2)

**Given** chạm một dòng (mobile) hoặc Enter trên hàng bảng (desktop: ngăn bên)
**When** mở S12
**Then** thấy đủ trường, Người tạo, người sửa cuối, và nút Sửa/Xoá theo Vai trò; Người xem không có Sửa/Xoá (UX-DR151)

**Given** Home
**When** có Giao dịch
**Then** Period card hiện Kỳ hiện tại (nhãn tĩnh, ngày N/M, Thu, Chi, Còn lại) và "Giao dịch gần đây" 5 dòng với lối "Xem tất cả trong Sổ" (UX-DR124)

### Story 3.11: Sửa, xoá và khôi phục Giao dịch

As a Chủ hộ hoặc Người ghi,
I want sửa hoặc xoá một Giao dịch và lấy lại khi lỡ tay,
So that sổ luôn đúng mà không sợ mất dữ liệu.

**Acceptance Criteria:**

**Given** S12 của Giao dịch
**When** bấm Sửa
**Then** S11 mở với giá trị hiện tại; lưu ghi `write_op = update` qua `LedgerWriter`; người sửa cuối cập nhật (FR-14, AD-12)

**Given** bấm Xoá
**When** xác nhận
**Then** xoá mềm (`deleted_at`); S12 đóng, tiêu điểm tới hàng kế tiếp (hoặc hàng trước nếu là hàng cuối), snackbar (FR-14, UX-DR316)

**Given** Hộ › Thùng rác (S33)
**When** mở
**Then** Giao dịch đã xoá còn trong 30 ngày, mỗi dòng "Còn N ngày để khôi phục"; khôi phục từng dòng (`write_op = restore`) bởi người có quyền sửa; quá 30 ngày không khôi phục được (FR-14, AD-12, UX-DR172)
**And** Thùng rác trống hiện một câu nói danh sách là gì (UX-DR265)

**Given** một máy sửa và một máy khác xoá cùng Giao dịch
**When** đồng bộ
**Then** xoá thắng, bất kể thời điểm sửa; Giao dịch vẫn khôi phục được (FR-15, AD-12)

### Story 3.12: Lịch sử sửa, xung đột và thay đổi bị từ chối

As a Thành viên,
I want xem ai sửa Giao dịch, lúc nào, trước và sau thế nào,
So that khi hai người cùng sửa lúc mất mạng, không bản sửa nào mất hẳn.

**Acceptance Criteria:**

**Given** Giao dịch được sửa
**When** `LedgerWriter` ghi
**Then** cùng batch ghi một mục `history` (ai, lúc nào, giá trị trước/sau); tạo mới không sinh mục lịch sử (FR-15, AD-8)

**Given** S12
**When** mở "Lịch sử sửa"
**Then** mọi Thành viên được xem Giao dịch đều thấy các phiên bản theo thời gian (FR-15)

**Given** Minh và Lan cùng sửa một Giao dịch khi cả hai offline
**When** đồng bộ
**Then** bản có `edited_at` muộn hơn được giữ cho cả Giao dịch (không ghép từng trường); bản thua được ghi vào Lịch sử sửa thành `rejected_version`; người thua thấy trên dòng "Bản sửa của bạn không được giữ — xem Lịch sử sửa" (tới khi mở S12) và trên Home "N thay đổi cần xem lại", thông báo một lần, không hộp thoại chặn (FR-15, AD-12, AD-20, UX-DR255, UJ-2)

**Given** đồng hồ máy nhanh hơn giờ máy chủ > 5 phút
**When** đồng bộ một bản sửa
**Then** báo "Kiểm tra giờ trên máy", bản sửa vẫn nằm trên máy tới khi chỉnh giờ (FR-15, AD-12)

**Given** outbox có batch bị từ chối (Story 3.3b)
**When** phân loại
**Then** lý do lấy theo thứ tự của AD-20 từ trạng thái máy chủ: mất quyền, schema cũ, đã bị xoá, lệch giờ, bản sửa cũ hơn, không rõ lý do; batch vào danh sách "Không đồng bộ được" để xem lại hoặc sao chép; Home hiện "N thay đổi cần xem lại" (AD-20, UX-DR255)
**And** có test cho từng lý do trên Emulator

**Given** bản sửa của tôi đã được nhận rồi bị bản sửa của người khác ghi đè, mà bản kia được sửa trước lúc bản của tôi lên máy chủ
**When** listener nhận bản kia
**Then** tôi thấy cùng thông báo bản thua như trên; bản của tôi vẫn xem được trong Lịch sử sửa (AD-20, UX-DR255)

### Story 3.13: Chi tiết Tài khoản tiền và điều chỉnh số dư

As a Chủ hộ,
I want xem một Tài khoản tiền theo ngày, tháng, năm và chỉnh số dư cho khớp ngân hàng,
So that cuối kỳ tôi đối chiếu được và sửa chênh lệch bằng một Giao dịch rõ ràng.

**Acceptance Criteria:**

**Given** chạm một tài khoản ở S24 hoặc khối Số dư trên Home
**When** mở S26
**Then** bộ chuyển Ngày / Tháng / Năm hiện Giao dịch, tổng tiền vào, tổng tiền ra, Số dư cuối mỗi khoảng; mọi Thành viên xem được (FR-7, UX-DR165, UX-DR371)

**Given** Chủ hộ ở S26 bấm "Điều chỉnh số dư"
**When** nhập số dư thực tế
**Then** hệ thống tạo một Giao dịch với `origin = adjustment` bằng chênh lệch, đánh dấu riêng trên dòng ("điều chỉnh"); Người ghi và Người xem không có nút này (FR-8, UX-DR375)
**And** quy tắc cho Quỹ riêng (chủ Quỹ tự điều chỉnh, D-1) làm ở Epic 6; công tắc loại Giao dịch điều chỉnh khỏi báo cáo ở Epic 4

### Story 3.14: Mẫu giao dịch và ghi nhanh từ Mẫu

As a người ghi sổ,
I want lưu các khoản hay ghi thành Mẫu và ghi lại bằng một chạm,
So that ghi tiền đi chợ chỉ mất tối đa 3 thao tác, trên Android lẫn web điện thoại.

**Acceptance Criteria:**

**Given** Hộ › Mẫu giao dịch (S31) hoặc *Sửa* trên hàng Mẫu ở Home
**When** tạo Mẫu
**Then** form như S11 nhưng số tiền tuỳ chọn; Mẫu Thu/Chi điền sẵn Danh mục, Tài khoản tiền (kể cả Quỹ), ghi chú, Tag; Mẫu Chuyển khoản điền Nguồn, Đích, không Danh mục; Chủ hộ và Người ghi tạo được (FR-16, UX-DR170)

**Given** Home có Mẫu
**When** xem hàng Mẫu (`template-chip`, cuộn ngang, có ‹ › trên expanded)
**Then** mỗi chip ghi tên Mẫu + dòng phụ "số tiền · Tài khoản tiền"; chạm → S11 điền sẵn, tiêu điểm vào ô số tiền nếu Mẫu chưa có số tiền (UX-DR195)

**Given** app đã mở khoá trên Android hoặc web điện thoại
**When** ghi từ Mẫu "Đi chợ"
**Then** từ lúc mở app tới lúc lưu ≤ 3 thao tác (chạm Mẫu → gõ số tiền → Lưu); có test đo đường đi này (FR-16, FR-21, UX-DR396)

**Given** Người xem
**When** xem Home
**Then** không có hàng Mẫu (UX-DR274)

### Story 3.15: Gợi ý ghi chú

As a người ghi sổ,
I want app gợi ý những ghi chú tôi đã dùng khi tôi gõ,
So that tôi không phải gõ lại "Đi chợ Big C" mỗi lần.

**Acceptance Criteria:**

**Given** ô Ghi chú ở S11
**When** gõ ≥ 1 ký tự [ASSUMPTION]
**Then** hiện tối đa 5 gợi ý từ ghi chú của các Giao dịch Người dùng được xem trong Hộ (không gồm Quỹ riêng của người khác); chạm hoặc ↑/↓ + Enter điền, Esc đóng danh sách (FR-16, UX-DR220, UX-DR373)

**Given** gợi ý được lưu
**When** lưu trữ
**Then** gợi ý thuộc Người dùng, ở `users/{uid}/note_suggestions` (truy vấn có `limit`); việc đặt lại lịch sử gợi ý làm ở Epic 13 (AD-3)

### Story 3.16: Xoá và khôi phục Tài khoản tiền

As a Chủ hộ,
I want xoá một Tài khoản tiền không dùng nữa và khôi phục khi cần,
So that danh sách gọn mà Số dư các tài khoản khác vẫn đúng.

**Acceptance Criteria:**

**Given** Chủ hộ xoá một Tài khoản tiền ở S25
**When** màn xác nhận hiện
**Then** nêu số Giao dịch bị ảnh hưởng và liệt kê các Tài khoản tiền khác có Chuyển khoản với tài khoản này (FR-7, UX-DR370)

**Given** tài khoản đã xoá
**When** xem sổ và báo cáo
**Then** Thu/Chi của tài khoản đó không hiện tới khi khôi phục; Chuyển khoản với tài khoản còn dùng vẫn hiện ở phía còn dùng và vẫn tính vào Số dư của nó; quy tắc nằm trong `ledgerVisibility`/`balanceContribution`; không ghi gì vào Giao dịch (FR-7, AD-11) [ASSUMPTION: kiểm tra trên máy đang dùng MM]

**Given** lối "Tài khoản tiền đã xoá" cuối S24 (S28)
**When** Chủ hộ khôi phục
**Then** tài khoản và Thu/Chi của nó trở lại; khôi phục không giới hạn thời gian; Rules cho `accounts` nhận `restore` không giới hạn thời gian (ngoại lệ AD-12), có test Rules (FR-7, AD-12, UX-DR167)

### Story 3.18: Xoá Danh mục và chuyển Giao dịch sang Danh mục khác

As a Chủ hộ,
I want xoá một Danh mục không dùng nữa, và nếu nó đã có Giao dịch thì chọn Danh mục cùng loại để nhận các Giao dịch đó,
So that danh sách Danh mục gọn mà báo cáo, Ngân sách và Số dư vẫn đúng.

**Acceptance Criteria:**

**Given** hàm domain thuần `effectiveCategoryId(categoryId, categoriesById)`
**When** Danh mục đã xoá có `replaced_by`
**Then** đi theo chuỗi `replaced_by` tới Danh mục chưa xoá (tối đa 10 bước; gặp vòng hay thiếu thì dừng ở Danh mục cuối đọc được); có unit test cho chuỗi A→B→C, vòng, thiếu, `replaced_by = null` (FR-12, AD-27)

**Given** `LedgerStore`
**When** dựng entity có `category_id` (Giao dịch kể cả phí và Thùng rác, Mẫu; quy tắc định kỳ, Trả góp, Ngân sách, đề xuất AI nếu đã có trong code lúc làm story này)
**Then** áp `effectiveCategoryId` một lần và giữ `storedCategoryId`; sổ, báo cáo theo Danh mục, tìm và lọc, file xuất, ghi từ Mẫu chỉ thấy Danh mục hiệu lực mà không tự giải; Ngân sách có `category_id` đã xoá bị bỏ khỏi danh sách; contract test "xoá có chuyển → báo cáo theo Danh mục của Kỳ cộng dồn vào Danh mục nhận, tổng Chi không đổi" (FR-12, FR-24, FR-26, AD-2, AD-11, AD-27)

**Given** Chủ hộ ở S30
**When** chọn "Xoá" trong menu ⋮ của một hàng, hoặc "Xoá Danh mục" cuối form sửa
**Then** app đếm Giao dịch Chủ hộ thấy (kể cả Thùng rác) của Danh mục đó và của mọi Danh mục con; Danh mục hệ thống (`adjustment-category:{kind}`) không có hành động này; Người ghi và Người xem không có hành động này (FR-12, FR-5, UX-DR415)

**Given** số đếm là 0
**When** Chủ hộ xác nhận ở `confirm-dialog` "Xoá Danh mục <tên>?" (Danh mục cha: thêm "Cũng xoá N Danh mục con: …")
**Then** một batch `LedgerWriter` xoá mềm Danh mục đó và các con (`write_op = delete`, `replaced_by = null`); chạy offline; snackbar "Đã xoá <tên>" + "Hoàn tác" (FR-12, AD-12, AD-20, AD-27)

**Given** số đếm lớn hơn 0
**When** màn "Xoá Danh mục <tên>" hiện
**Then** có câu số Giao dịch, danh sách Danh mục con sẽ xoá kèm gợi ý chuyển Danh mục con sang cha khác trước, hàng "Chuyển sang" (picker chỉ Danh mục chưa xoá, chưa ẩn, cùng loại, không chính nó và con của nó; Danh mục con chọn sẵn Danh mục cha của nó), dòng tóm tắt (Mẫu, Giao dịch định kỳ, Quỹ riêng của mọi người chuyển theo; Ngân sách bị bỏ nếu có), nút "Chuyển và xoá" tắt tới khi chọn với lý do "Chọn Danh mục nhận" (FR-12, UX-DR415)

**Given** Chủ hộ chạm "Chuyển và xoá"
**When** lưu
**Then** một batch `LedgerWriter` xoá mềm Danh mục đó và các con với `replaced_by = <Danh mục nhận>`; không ghi Giao dịch, Mẫu, quy tắc định kỳ hay Ngân sách nào, không gọi Command; chạy được offline; Sổ, báo cáo, Ngân sách tính lại ngay; snackbar "Đã xoá <tên>, Giao dịch chuyển sang <Danh mục nhận>" + "Hoàn tác" (FR-12, AD-20, AD-25, AD-27)

**Given** Chủ hộ chạm "Hoàn tác"
**When** lưu
**Then** `restore` (AD-12) đúng các document của batch xoá, đặt `replaced_by` về null; Danh mục, Danh mục con và mọi Giao dịch trở lại như cũ; ngoài snackbar này Danh mục đã xoá không có trong Thùng rác (FR-12) [ASSUMPTION]

**Given** Thành viên khác có Thu/Chi trong Quỹ riêng của mình ở Danh mục đã xoá
**When** máy họ nhận bản xoá
**Then** `LedgerStore` của chính họ giải sang Danh mục nhận; Chủ hộ không đọc, không ghi vùng riêng đó và số đếm của Chủ hộ không gồm các Giao dịch này; Danh mục xoá với `replaced_by = null` mà còn Giao dịch trỏ tới thì hiện tên cũ + " (đã xoá)" và vẫn tính trong báo cáo; sửa Giao dịch đó thì phải chọn Danh mục đang dùng (FR-12, FR-13, AD-3, AD-27)

**Given** một máy offline ghi Chi vào Danh mục mà Chủ hộ vừa xoá có chuyển
**When** máy đó đồng bộ
**Then** Giao dịch vẫn lên máy chủ (Rules không kiểm Danh mục còn sống) và hiện dưới Danh mục nhận ở mọi máy; Danh mục đã xoá biến khỏi bộ chọn của máy đó sau đồng bộ (FR-12, FR-20, AD-27)

**Given** Giao dịch, Mẫu hoặc quy tắc định kỳ trỏ tới Danh mục đã xoá được sửa vì lý do khác
**When** lưu
**Then** `LedgerWriter` ghi `category_id` hiệu lực; Lịch sử sửa của Giao dịch được chuyển không có mục mới vì việc xoá; phiên bản cũ hiện tên Danh mục cũ + " (đã xoá)" (FR-15, AD-27) [ASSUMPTION]

**Given** Danh mục "Phí" bị xoá
**When** ghi Chuyển khoản có phí
**Then** ô "Danh mục phí" không điền sẵn, người ghi chọn; phí cũ hiện dưới Danh mục nhận (FR-14) [ASSUMPTION]

**Given** `firestore.rules` cho `categories`
**When** ghi
**Then** `replaced_by` chỉ được đặt trong `delete`: null, hoặc ID Danh mục chưa xoá cùng `kind`, khác chính nó (`getAfter`; `LedgerWriter` đếm 1 tra cứu mỗi document); bất biến trên xác ghi; `restore` phải đặt null; comment "the app only hides a category" được sửa; mỗi trường hợp có test Rules trên Emulator, kể cả Người ghi bị từ chối (FR-5, AD-6, AD-12, AD-27)

**Given** mã phía máy chủ đọc Danh mục đã có lúc làm story này (MCP, Epic 14)
**When** đọc
**Then** dùng cùng quy tắc giải: `list_categories` bỏ Danh mục đã xoá, `list_transactions` trả `category_id` hiệu lực, `propose_*` từ chối Danh mục đã xoá, có test; nếu Epic 14 chưa làm thì không có việc gì ở đây (AD-26, AD-27)

**Given** golden và automation test
**When** chạy
**Then** golden cho `confirm-dialog` xoá và màn "Xoá Danh mục" (compact, expanded; sáng, tối); automation test (`integration_test`, Emulator): tạo Danh mục "Cà phê" có 2 Chi → xoá, chuyển sang "Ăn uống" → báo cáo theo Danh mục chỉ còn "Ăn uống" với tổng cộng dồn → Hoàn tác → "Cà phê" trở lại; xoá một Danh mục trống; có `takeScreenshot` ở từng bước

## Epic 4: Xem sổ, Kỳ và báo cáo cơ bản

Sổ theo Lịch, Tuần, Tháng, Tổng kết; tìm kiếm và lọc nhiều điều kiện trên điện thoại lẫn bảng máy tính; Kỳ tuỳ chỉnh; báo cáo theo Danh mục, Tài khoản tiền, Quỹ, Người tạo. Hết epic này là mốc chủ sản phẩm tự dùng song song Money Manager trên một **Hộ thử** (P6).

**FRs:** FR-23, FR-24 (cơ bản), FR-25 (Lịch, Tuần, Tháng, Tổng kết, tìm, lọc; tiêu đề ngày, Story 4.12), FR-12 (icon Danh mục), FR-7 và FR-14 (ghi từ tiêu đề ngày, điền sẵn Tài khoản tiền ở S26/S27, Story 4.12); cách bày của FR-5, FR-7, FR-8, FR-10, FR-13, FR-14, FR-15, FR-24, FR-25, FR-26 (bố cục gọn, Story 4.13–4.19) · **NFR:** NFR-11 (báo cáo; cỡ chữ 200% ở mọi màn đổi bố cục) · **Kiến trúc:** AD-2, AD-9, AD-11 · **UX-DR:** UX-DR19–UX-DR22 (bảng màu biểu đồ), UX-DR125, UX-DR152, UX-DR153, UX-DR155, UX-DR162, UX-DR187–UX-DR190, UX-DR196, UX-DR197, UX-DR207, UX-DR210–UX-DR213, UX-DR298, UX-DR307, UX-DR309, UX-DR311, UX-DR358, UX-DR359, UX-DR376; component `period-selector`, `view-switcher`, `filter-chip`, `filter-chip-active`, `calendar-cell`, `period-row`, `chart-frame`, `primary-tabs`, `segmented-tabs`, `summary-card`
**UX-DR bổ sung (rà độ phủ):** UX-DR127 (A), UX-DR241, UX-DR242, UX-DR260, UX-DR261, UX-DR403, UX-DR404; UX-DR28, UX-DR407, UX-DR408 (bộ icon, Sprint Change Proposal 05/12/2026); UX-DR32, UX-DR416 (ô nhập viền làm nhẹ, Sprint Change Proposal 07/12/2026); UX-DR74, UX-DR194, UX-DR315, UX-DR421–UX-DR424 (nút ghi ở Home và desktop, Sprint Change Proposal 08/12/2026); UX-DR49, UX-DR205, UX-DR425–UX-DR427 (tiêu đề ngày chạm để ghi, điền sẵn Tài khoản tiền, Sprint Change Proposal 08/12/2026); UX-DR428–UX-DR444 và các UX-DR sửa theo chúng: UX-DR41, UX-DR44, UX-DR46, UX-DR48, UX-DR73, UX-DR81, UX-DR120, UX-DR121, UX-DR123, UX-DR124, UX-DR126–UX-DR129, UX-DR138, UX-DR163, UX-DR168, UX-DR173, UX-DR176, UX-DR182, UX-DR244, UX-DR311, UX-DR364, UX-DR369, UX-DR376 (bố cục gọn, Sprint Change Proposal 08/12/2026, bố cục gọn); component `day-group`, `summary-strip`, `scope-note`, `book-toolbar`, `settings-row`, `page-layout`; UX-DR450–UX-DR455 và các UX-DR sửa theo chúng: UX-DR28, UX-DR48, UX-DR74, UX-DR124, UX-DR173, UX-DR407, UX-DR422 (Ghi nhanh ba ô, độ tương phản, màu icon Danh mục, Sprint Change Proposal 10/12/2026); component `quick-entry-tile`, `category-icon`, nhóm token `category-colors`
**Story đã xong bị bố cục gọn thay một phần** (không mở lại; Story 4.13–4.19 sửa code của chúng, chi tiết trong proposal): 1.4 (thanh dưới 5 tab), 1.7 và 1.11 (bố cục Cài đặt), 2.x (hub Hộ, nút Tạo Lời mời), 3.4, 3.5 (nút tạo ở S24, S29), 3.8 (thứ tự trường S11), 3.10–3.12 (nút ở chân S12, "Người sửa cuối"), 3.13 (nút ở S26), 4.1, 4.2 (chú thích dưới period-selector), 4.4 (thẻ Tổng kết), 4.5 (ô tìm và chip dưới khoảng), 4.6, 4.7 (thẻ tóm tắt, bộ chuyển Chi · Thu, công tắc điều chỉnh), 7.6 (biểu đồ tài sản ròng ở đầu S24), 10.1, 10.2 (nút "Sửa Ngân sách"); chữ của AC cũ trong các story đó (ví dụ "tab Hộ", "Hộ › …", "Money accounts") đọc theo đường mới của Story 4.19.

### Story 4.1: Kỳ tuỳ chỉnh và ngày đầu tuần

As a Chủ hộ,
I want đặt ngày bắt đầu Kỳ theo ngày nhận lương và ngày đầu tuần cho cả Hộ,
So that báo cáo tháng và tuần của vợ chồng tôi luôn giống nhau.

**Acceptance Criteria:**

**Given** Chủ hộ ở S23 Cài đặt Hộ
**When** đổi ngày bắt đầu Kỳ (1–28) hoặc ngày đầu tuần (mặc định Thứ Hai [ASSUMPTION])
**Then** `confirm-dialog` nói các báo cáo sẽ tính lại; xác nhận thì ghi `settings/period`; Người ghi xem chỉ đọc [ASSUMPTION], Người xem không sửa (FR-23, UX-DR162, UX-DR204)
**And** đây là cài đặt của Hộ, không phải của máy (khác Money Manager có chủ đích)

**Given** ngày bắt đầu Kỳ vừa đổi
**When** xem Sổ, Home, báo cáo
**Then** mọi Kỳ, kể cả Kỳ hiện tại, tính lại ngay theo ranh giới mới; không Giao dịch nào bị ghi lại (FR-23, AD-11) [ASSUMPTION: kiểm tra trên máy đang dùng MM]

### Story 4.2: Bộ chọn khoảng và cách xem Lịch

As a Thành viên,
I want lùi tiến giữa các Kỳ và xem lịch tháng có Thu, Chi từng ngày,
So that tôi nhìn ra ngày nào chi nhiều.

**Acceptance Criteria:**

**Given** Sổ có `view-switcher` Ngày · Lịch · Tuần · Tháng · Tổng kết (cuộn ngang trên compact; "Notes" thêm ở Epic 11)
**When** dùng `period-selector`
**Then** `‹ khoảng ›` lùi/tiến theo cách xem; chạm nhãn mở bottom-sheet "Khoảng báo cáo" Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn có dấu check; không vuốt ngang để đổi Kỳ; Home không có bộ chọn này (UX-DR187, UX-DR188)

**Given** cách xem Lịch
**When** mở
**Then** lịch tháng của Kỳ: mỗi `calendar-cell` có Thu, Chi có dấu; Còn lại của Kỳ ở thẻ tổng; chạm ô → cách xem Ngày ở ngày đó [ASSUMPTION, theo MM] (FR-25, UX-DR207, UX-DR358)
**And** mỗi ô đọc thành một mục ("Thứ Ba, 24 tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng"), ngày trống vẫn nhận tiêu điểm, hôm nay thêm "hôm nay" (UX-DR307)

**Given** cỡ chữ > 130%
**When** xem Lịch
**Then** ô chỉ hiện Chi có dấu; ≥ 175% Lịch hiện thành danh sách ngày theo tuần [ASSUMPTION ngưỡng] (UX-DR298)

### Story 4.3: Cách xem Tuần và Tháng

As a Thành viên,
I want xem tổng Thu, Chi, Còn lại từng tuần trong Kỳ và từng Kỳ trong năm,
So that tôi so được các tuần, các tháng với nhau như trên Money Manager.

**Acceptance Criteria:**

**Given** cách xem Tuần
**When** mở
**Then** mỗi tuần trong Kỳ là một `period-row` Thu / Chi / Còn lại, tuần theo ngày đầu tuần của Hộ; tuần đầu/cuối Kỳ có thể < 7 ngày vì cắt ở ranh giới Kỳ (FR-25, UX-DR359) [ASSUMPTION: kiểm tra trên máy đang dùng MM]

**Given** cách xem Tháng
**When** mở
**Then** mỗi Kỳ trong năm là một dòng Thu / Chi / Còn lại; bộ chọn khoảng đổi theo năm [ASSUMPTION] (FR-25, UX-DR359)

**Given** chạm một dòng Tuần hoặc Tháng
**When** mở
**Then** sang cách xem Ngày lọc theo khoảng đó [ASSUMPTION] (UX-DR207)
**And** mỗi dòng đọc "Tuần 16 đến 22 tháng 11: Thu …, Chi …, Còn lại …"; ở cỡ chữ lớn ba cột xếp dọc (UX-DR298, UX-DR307)

### Story 4.4: Cách xem Tổng kết

As a Thành viên,
I want một màn tóm tắt Kỳ: Thu, Chi, Còn lại và chi theo từng Tài khoản tiền,
So that tôi nắm tình hình tháng này trong một cái nhìn.

**Acceptance Criteria:**

**Given** cách xem Tổng kết
**When** mở cho một Kỳ
**Then** thấy Thu, Chi, Còn lại của Kỳ và chi theo Tài khoản tiền; mỗi khoản Chi (kể cả phí) thuộc đúng một Tài khoản tiền nên tổng các dòng bằng tổng Chi (FR-25, FR-24, UX-DR359)
**And** khối Ngân sách rút gọn thêm khi có Ngân sách (Epic 10); dòng Carry-over thêm ở Epic 8

**Given** mọi thẻ tổng của Sổ, Home, Tổng kết
**When** hiển thị
**Then** `summary-card` ghi "Không gồm Chuyển khoản nội bộ" và "Không gồm Quỹ riêng của người khác" (luôn hiện, kể cả khi Hộ chưa có Quỹ riêng); mọi tổng bằng Tiền chính (FR-13, FR-25, UX-DR189)

### Story 4.5: Tìm kiếm và lọc nhiều điều kiện

As a Chủ hộ đối chiếu cuối kỳ,
I want tìm theo ghi chú và lọc theo Tài khoản tiền, Danh mục, Người tạo, Tag, Loại, khoảng thời gian,
So that tôi so từng dòng với sao kê ngân hàng.

**Acceptance Criteria:**

**Given** Sổ (mobile) hoặc bảng S14 (desktop)
**When** dùng `filter-chip` theo đúng thứ tự Tài khoản tiền (chọn nhiều, hoặc theo loại, ví dụ "Mọi Quỹ") · Danh mục · Người tạo · Tag · Loại · Khoảng thời gian (mặc định "Cả Kỳ")
**Then** kết quả là giao của mọi điều kiện; chip đang lọc có nút ✕ riêng; không có chip Quỹ riêng (FR-25, UX-DR196)
**And** tìm theo ghi chú tìm trong ghi chú Giao dịch (Ghi chú theo ngày thêm vào tìm kiếm ở Epic 11)

**Given** đang tìm hoặc lọc
**When** kết quả ổn định
**Then** "Tổng của kết quả" (Sổ: `summary-card` trên nhóm ngày; S14: dải chân bảng) hiện "N Giao dịch khớp" + Thu, Chi, Còn lại của kết quả, cùng quy tắc Chuyển khoản; trình đọc màn hình được báo "N Giao dịch khớp" (FR-25, UX-DR197, UX-DR310)

**Given** S14 lọc theo một Tài khoản tiền
**When** xem
**Then** có thẻ theo Tài khoản tiền năm ô Số dư đầu · Thu · Chi · Chuyển khoản vào · Chuyển khoản ra + Số dư cuối, để đối chiếu với sao kê (UX-DR190, UJ-3)
**And** bộ lọc được giữ khi xoay máy hay đổi cỡ cửa sổ (UX-DR394)

### Story 4.6: Báo cáo theo Danh mục

As a Thành viên,
I want xem Thu, Chi theo Danh mục cho tuần, Kỳ, năm hoặc khoảng tuỳ chọn,
So that tôi biết tiền nhà mình đi đâu.

**Acceptance Criteria:**

**Given** tab Báo cáo (S16) với `primary-tabs` Báo cáo · Xu hướng · Ngân sách (Xu hướng và Ngân sách bật ở Epic 10)
**When** mở lần đầu
**Then** tab Báo cáo hiện thẻ tóm tắt Thu, Chi, chênh lệch của khoảng đang chọn (Tuần · Tháng (Kỳ) · Năm · Tuỳ chọn), giữ tab đang xem trong phiên (FR-24, UX-DR125, UX-DR155)

**Given** `segmented-tabs` Danh mục · Tài khoản tiền · Quỹ · Người tạo, đang ở Danh mục (bộ chuyển Chi · Thu, mặc định Chi)
**When** xem
**Then** biểu đồ trong `chart-frame` dùng bảng màu biểu đồ V1, có dòng tóm tắt bằng chữ và nút "Xem dạng bảng"; breakdown hai cấp, chạm Danh mục cha mở/gập Danh mục con, đọc "đã mở"/"đã gập" (UX-DR19–UX-DR22, UX-DR210, UX-DR212, UX-DR309)
**And** số tiền âm trừ thẳng vào Danh mục của nó; phí chuyển khoản tính là Chi; Chuyển khoản không tính; Giao dịch của Tài khoản tiền tắt "Tính vào tổng" vẫn tính (FR-24)

**Given** báo cáo
**When** hiển thị
**Then** heading "Tóm tắt", "Biểu đồ", "Chi tiết theo <tab>"; chú thích "Không gồm Quỹ riêng của người khác"; không vỡ ở cỡ chữ 200% (UX-DR311, UX-DR189, NFR-11)

### Story 4.7: Báo cáo theo Tài khoản tiền, Quỹ, Người tạo và loại Giao dịch điều chỉnh

As a Chủ hộ,
I want xem Thu, Chi theo Tài khoản tiền, theo Quỹ (kèm tiền nạp, rút) và theo người ghi, và loại Giao dịch điều chỉnh khi cần,
So that tôi biết mỗi tài khoản, mỗi quỹ, mỗi người đã chi bao nhiêu mà không bị số điều chỉnh làm lệch.

**Acceptance Criteria:**

**Given** tab Tài khoản tiền
**When** xem
**Then** mỗi khoản Chi thuộc đúng một Tài khoản tiền (kể cả phí chuyển khoản, thuộc Nguồn), tổng các dòng = tổng Chi của báo cáo (FR-24)

**Given** tab Quỹ
**When** xem
**Then** chỉ gồm Tài khoản tiền loại Quỹ: Thu, Chi từng Quỹ và tiền nạp vào, rút ra (Chuyển khoản, không tính vào Thu/Chi) [ASSUMPTION] (FR-24, FR-13)

**Given** tab Người tạo
**When** xem
**Then** Thu, Chi theo Người tạo, kể cả Thành viên đã rời (giữ tên) (FR-24, FR-6)

**Given** công tắc "Loại Giao dịch điều chỉnh khỏi Thu/Chi" ngay dưới thẻ tóm tắt (mặc định tắt, theo phiên xem)
**When** bật
**Then** tóm tắt và breakdown bỏ Giao dịch `origin = adjustment`, chú thích thêm "Đã loại Giao dịch điều chỉnh"; Sổ, Home không đổi (FR-8, UX-DR376)

### Story 4.8: Bộ icon Material Symbols Rounded

As a người dùng OurMoney,
I want icon trong app nhẹ nhàng, đồng bộ và hiện đại,
So that app dễ nhìn và trông như một sản phẩm hoàn chỉnh.

**Acceptance Criteria:**

**Given** mọi màn hình đã có
**When** hiển thị icon
**Then** icon lấy từ `material_symbols_icons` kiểu Rounded, weight 300, fill 0; không còn `Icons.*` nào trong `lib/` (UX-DR28)

**Given** bottom-nav, sidebar-nav, view-switcher, segmented-tabs, type-selector
**When** một mục đang chọn
**Then** icon của mục đó fill 1, các mục khác fill 0; trạng thái chọn vẫn có nền/chữ đậm như cũ, không chỉ dựa vào icon (UX-DR18, UX-DR28)

**Given** bản release Android (`--flavor dev --release`) và web (`flutter build web --release`)
**When** mở các màn có icon đang chọn
**Then** fill và weight hiển thị đúng sau tree-shake icon; nếu trục biến thiên mất sau tree-shake thì ghi lại cách xử lý đã chọn trong spec (ví dụ dùng font tĩnh của package) và có test hoặc bước kiểm tay ghi trong Verification

**Given** `tool/check_imports.dart` (hoặc lint tương đương)
**When** chạy trên `lib/`
**Then** báo lỗi nếu có `Icons.` của Flutter, để màn mới không quay lại bộ cũ

**Given** golden test
**When** chạy
**Then** golden Windows chụp lại trong story, golden Linux chụp lại ở bước QA của epic; spine §Stack ghi `material_symbols_icons` 4.2960.0

### Story 4.9: Icon Danh mục Phosphor duotone

As a Chủ hộ,
I want mỗi Danh mục có icon riêng và tự chọn được icon,
So that cả nhà nhận ra Danh mục trong Sổ và báo cáo chỉ bằng một cái liếc.

**Acceptance Criteria:**

**Given** Danh mục (`households/{hid}/categories/{id}`)
**When** lưu
**Then** có trường `icon`: khoá trong catalog icon Danh mục của app (chuỗi `[a-z0-9-]`, ≤ 40 ký tự) hoặc null; Rules kiểm kiểu và độ dài, chỉ Chủ hộ ghi như các trường khác, có test Rules (FR-12, FR-5)

**Given** Hộ mới tạo qua Command `create_household`
**When** ghi bộ Danh mục mặc định
**Then** mỗi Danh mục mặc định có icon phù hợp từ catalog (ví dụ Ăn uống `fork-knife`, Đi lại `bus`, Lương `money`), có test Command (FR-12, FR-44)

**Given** S30, form tạo hoặc sửa Danh mục (Chủ hộ)
**When** chạm hàng "Icon"
**Then** mở `category-icon-picker`: lưới icon tuyển sẵn chia nhóm, ô tìm theo tên (vi, en), ô "Không icon"; chọn xong form hiện icon mới, Lưu ghi qua use case hiện có (UX-DR408, FR-12)

**Given** Danh mục có icon
**When** hiện ở transaction-row, picker-sheet chọn Danh mục, báo cáo theo Danh mục, Thùng rác, Ngân sách
**Then** `CategoryIcon` vẽ Phosphor duotone theo UX-DR407 ở cả sáng lẫn tối; Danh mục không có icon hoặc khoá lạ (app cũ gặp catalog mới) hiện chữ cái đầu; trình đọc màn hình vẫn bỏ qua icon vì tên luôn đứng cạnh (UX-DR407)

**Given** Hộ đã có từ trước (bản dev)
**When** mở app sau story này
**Then** Danh mục cũ không có icon vẫn hiện chữ cái đầu; không có migration tự động gán icon `[ASSUMPTION]`

**Given** catalog icon Danh mục
**When** build release
**Then** là map hằng (khoá → `PhosphorIconData` duotone + tên vi/en) trong `presentation/`, để icon được tree-shake; spine §Stack ghi `phosphor_flutter` 2.1.0

### Story 4.10: Ô nhập viền làm nhẹ

As a người dùng OurMoney,
I want các ô nhập trông nhẹ nhàng và dễ đọc hơn,
So that form ghi Giao dịch và các form khác không còn giống một chồng hộp viền đậm.

**Acceptance Criteria:**

**Given** theme sáng và tối (`app_theme.dart`)
**When** dựng `InputDecorationThemeData`
**Then** ô không có nền, viền 1px `outline-field` (sáng #879290, tối #5E7A76, lấy từ token DESIGN, không suy ra trong code), bo `rounded.md`, tiêu điểm viền 2px `primary`, lỗi viền `error` + `field-error`; minHeight 56 và padding giữ nguyên (UX-DR32, UX-DR416)

**Given** một ô trống chưa có tiêu điểm
**When** hiển thị
**Then** nhãn nằm trong ô, cỡ `body-lg`; khi ô có tiêu điểm hoặc có giá trị, nhãn nổi lên viền trên cỡ `label-md` (`primary` khi có tiêu điểm); gợi ý chỉ hiện khi có tiêu điểm và còn trống; nhãn vẫn là tên đọc được của ô cho trình đọc màn hình (UX-DR32)

**Given** ô chọn mở sheet hoặc picker (Nguồn, Đích, Danh mục, Danh mục phí, Tài khoản tiền, Quỹ, ô chọn trong form Tài khoản tiền, Danh mục, Mẫu)
**When** hiển thị
**Then** icon cuối là `chevron_right` (Symbols Rounded); ô gõ chữ không có mũi tên ở cuối (UX-DR32)

**Given** `AmountInput` (tự vẽ khung bằng `BoxDecoration`, không đi qua theme) và `date-time-field`
**When** hiển thị ở mọi trạng thái
**Then** viền dùng `outline-field` như ô nhập khác; `date-time-field` không nền và bo `rounded.md`; `amount-input` giữ nền và bo góc của nó (UX-DR416)

**Given** các chỗ tự khai `InputDecoration` riêng (ví dụ ô tìm trong `book_filter_bar.dart`, ô trong `record_fields.dart`)
**When** hiển thị
**Then** theo cùng kiểu, không giữ lại viền `outline` hay nền cũ; không màn nào đặt màu viền ô nhập riêng

**Given** golden test và widget test
**When** chạy
**Then** golden Windows chụp lại trong story, golden Linux ở bước QA của epic; widget test tìm ô theo nhãn vẫn qua; không đổi hành vi, chỉ đổi giao diện

### Story 4.11: Nút ghi rõ ràng ở Home và trên desktop

As a Chủ hộ hoặc Người ghi,
I want nút ghi ở Home trông rõ là nút thêm Giao dịch, và trên máy tính luôn có nút ghi ở mọi màn,
So that tôi không nhầm nút ghi với bộ lọc và ghi được một khoản trên web máy tính mà không phải tìm.

**Acceptance Criteria:**

**Given** Home của Thành viên được ghi (Chủ hộ, Người ghi không bị tạm khoá), ở mọi cỡ cửa sổ
**When** hiển thị phần "Ghi nhanh"
**Then** heading "Ghi nhanh" giữ nguyên; dưới nó là ba nút theo thứ tự "+ Ghi khoản chi" (nút chính: nền `primary`, chữ và icon `on-primary`, không bóng) · "+ Thu" · "⇄ Chuyển khoản" (nút phụ `button-secondary`: không nền, viền 1px `outline`, chữ và icon `primary`); `label-lg`, radius `lg`, minHeight 48, padding `0 space-md`, icon `add` / `add` / `swap_horiz` cỡ 20 theo màu chữ của nút (UX-DR421, UX-DR422, UX-DR74)
**And** không còn khung chung, gradient, mũi tên ↑/↓ hay nhãn danh từ trơn "Chi"/"Thu"; key `quick-record-expense`, `quick-record-income`, `quick-record-transfer` giữ nguyên để test cũ và integration test vẫn tìm được nút

**Given** bề rộng nội dung từ 320 đến 1600 và cỡ chữ 100%, 130%, 200%
**When** đặt ba nút
**Then** mỗi nút rộng theo nhãn, căn trái, cách nhau `space-sm`, không kéo giãn theo bề rộng màn (trên desktop không thành thanh tab); vừa một hàng thì một hàng, không vừa thì nút chính ở dòng 1, hai nút phụ ở dòng 2 [Vuong xác nhận 08/12]; ở 200% nhãn xuống dòng trong nút, không cắt, không tràn; `layout_stress_test` có ca cho phần này (UX-DR422, NFR-11)

**Given** điều khiển bằng bàn phím hoặc trình đọc màn hình
**When** tiêu điểm tới một nút ghi nhanh
**Then** chỉ hiện `focus-ring` hai tông; nền nút không đổi khi có tiêu điểm (không nền xám, không viền đậm trông như "đang chọn"); nút không có trạng thái chọn; nhãn đọc "Ghi khoản chi", "Ghi khoản thu", "Ghi Chuyển khoản" (chứa chữ hiện trên nút) với vai trò nút [Vuong xác nhận 08/12: nhãn đọc]; nhãn hiện và nhãn đọc qua ARB `vi` và `en` ("Add expense", "Income", "Transfer"; đọc "Add expense", "Add income", "Add transfer") [Vuong xác nhận 08/12: bản tiếng Anh] (UX-DR422, UX-DR194)

**Given** chạm hoặc nhấn Enter/Space trên một nút ghi nhanh
**When** form mở rồi đóng
**Then** mở S11 đúng tab (expanded: hộp thoại `record-form-panel`) như hiện nay; sau Lưu hoặc khi đóng không lưu, tiêu điểm về đúng nút đã mở (UX-DR194, UX-DR315)

**Given** bản web expanded (≥ 840) của Thành viên được ghi, ở bất kỳ màn nào (Home, Book, Báo cáo, Tài khoản tiền, Cài đặt…)
**When** hiển thị `sidebar-nav`
**Then** ngay dưới household-switcher + chip Vai trò, trên mục Home, có nút "+ Ghi giao dịch" (`sidebar-record-button`): nền `primary`, chữ và icon `add` `on-primary`, `label-lg`, cao 56, radius `lg`, rộng theo nhãn (không kéo hết 288), không bóng; thứ tự Tab trong sidebar: household-switcher → "+ Ghi giao dịch" → các mục điều hướng; nhãn đọc "Ghi giao dịch" (UX-DR423, UX-DR46, UX-DR123, UX-DR183, UX-DR244)

**Given** nút "+ Ghi giao dịch"
**When** chạm hoặc nhấn Enter/Space
**Then** mở `record-form-panel` tab Chi qua `openRecordForm` (cùng cách mở với các lối vào desktop khác: hiện là hộp thoại 560; nếu ngăn bên 440 trên Book đã được dựng thì ở Book dùng ngăn đó; story này không dựng ngăn bên); sau Lưu: ở Book tiêu điểm vào hàng vừa thêm, ở màn khác tiêu điểm về nút; đóng không lưu: tiêu điểm về nút (UX-DR423, UX-DR150, UX-DR315)

**Given** Book (S14) ở bản web expanded của Thành viên được ghi
**When** hiển thị đầu trang
**Then** căn phải theo thứ tự đọc: Xuất (menu ⋮ hiện có của Story 5.1) · "Chuyển khoản" (`button-secondary`, icon `swap_horiz`) · "+ Giao dịch mới" (nền `primary`, chữ `on-primary`, icon `add`, không bóng); "Chuyển khoản" mở `record-form-panel` tab Chuyển khoản, "Giao dịch mới" mở tab Chi; tiêu điểm sau Lưu vào hàng vừa thêm, đóng không lưu về nút đã mở (UX-DR424, UX-DR244, UX-DR150, UX-DR315)
**And** compact/medium không có hai nút này (đã có [+]); phím tắt `N` và thứ tự Tab đầy đủ của Book vẫn thuộc Story 11.5

**Given** Người xem, hoặc Người ghi tạm khoá
**When** xem Home, sidebar hoặc đầu trang Book
**Then** không có nút ghi nhanh, nút "+ Ghi giao dịch", "Chuyển khoản", "Giao dịch mới" (ẩn, không hiện mờ, không để lại khoảng trống); Xuất vẫn còn; Vai trò đổi khi đang mở thì các nút xuất hiện hoặc biến mất ngay, dùng cùng điều kiện "được ghi" với [+] (FR-5, UX-DR149, UX-DR423, UX-DR424)

**Given** chế độ sáng và tối, và từng chủ đề màu miễn phí (deepBlue, bigStone, money, indigoM3, sakura) của Story 1.11
**When** dựng các nút ghi
**Then** màu lấy từ `ColorScheme` của chủ đề đang chọn (`primary`, `on-primary`, `outline`), đổi chủ đề hay chế độ thì nút đổi theo ngay; không dùng `income`, `expense`, `income-text`, `expense-text`, `transfer` cho nền, viền, chữ hay icon của nút; không có mã hex viết thẳng (`color_literal_scan_test` vẫn qua); `on-primary` trên `primary` và `primary` trên nền màn đạt ≥ 4.5:1 ở mọi chủ đề cho chọn, sáng lẫn tối, có test (DESIGN §Chủ đề màu, UX-DR421)

**Given** test thiết kế đọc frontmatter DESIGN.md (`test/support/design_md.dart`)
**When** chạy
**Then** có test mới (ví dụ `test/presentation/home/home_design_md_test.dart`, thêm vào `shell_design_md_test.dart` và một test cho Book) so hằng số của `quick-record-button`, `button-secondary`, `sidebar-record-button`, `book-header-actions` với frontmatter; hằng số cũ không còn trong DESIGN (`panelBackground`, `panelRadius`, `iconSize` 18, typography `label-md`) bị bỏ khỏi `quick_record.dart` cùng test dùng chúng (`home_body_test.dart`, `record_form_screen_test.dart`, `record_transfer_test.dart`, `template_row_test.dart` nếu đụng `QuickRecordPanel`); test `sidebar-nav` và `fab-record` hiện có vẫn qua không sửa giá trị

**Given** golden test
**When** chạy
**Then** golden Windows chụp lại trong story, golden Linux ở bước QA của epic: ít nhất `home_templates_compact`, `home_offline_compact`, `shell_compact`, `shell_expanded`, `book_table_expanded`; thêm golden Home ở chế độ tối và một golden expanded có Home + sidebar ở chủ đề không mặc định (ví dụ sakura) để thấy nút theo chủ đề

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng ghi Giao dịch
**Then** có bước: Home compact chạm "+ Ghi khoản chi" → S11 tab Chi → Lưu → tiêu điểm về nút; rồi đặt cửa sổ expanded (`tester.view.physicalSize`, ≥ 840 logic) [Vuong xác nhận 08/12: cách đổi cỡ trong test]: nút "+ Ghi giao dịch" có ở sidebar trên Home và Báo cáo, chạm mở `record-form-panel` tab Chi; ở Book chạm "Chuyển khoản" mở tab Chuyển khoản; với Người xem không có các nút này; `takeScreenshot` ở Home compact và sidebar expanded

### Story 4.12: Tiêu đề ngày chạm để ghi và điền sẵn Tài khoản tiền

As a Chủ hộ hoặc Người ghi,
I want tiêu đề ngày dễ đọc như Money Manager, chạm vào là ghi một khoản cho đúng ngày đó, và trong chi tiết Tài khoản tiền thì form đã điền sẵn Tài khoản tiền,
So that tôi liếc sổ nhanh và ghi bù một khoản của ngày cũ hay của một tài khoản mà không phải chọn lại ngày và Tài khoản tiền.

**Acceptance Criteria:**

**Given** cách xem Ngày của Sổ (S13, compact/medium, cả danh sách ngày dưới Lịch), S26 và S27 ở mọi cỡ cửa sổ
**When** hiển thị một nhóm ngày
**Then** `day-group-header` là một hàng cao tối thiểu 48, padding `space-sm space-md`: bên trái số ngày `headline-lg` `on-surface` ("28"), chip thứ viết tắt `label-sm` bo `rounded.sm` padding `space-2xs space-xs` (vi "CN", "T2"…"T7" từ ARB; en "Sun", "Mon"…"Sat", dùng lại `bookWeekdayShort`), tháng.năm `body-sm` `on-surface-variant` ("11.2026"); bên phải Thu rồi Chi của ngày `label-md` tabular-nums, có dấu cả khi bằng 0, căn phải (UX-DR425, UX-DR49, UX-DR205, FR-25)
**And** chip Chủ nhật nền `error-container` chữ `on-error-container`; chip Thứ Bảy nền `primary-fixed` chữ `on-primary-fixed-variant`; Thứ Hai–Thứ Sáu nền `surface-container-highest` chữ `on-surface-variant`; không token màu hay typography mới, không mã hex (`color_literal_scan_test` vẫn qua) (UX-DR425)
**And** hôm nay: số ngày `primary` và chữ "Hôm nay" (`label-md` `primary`) sau tháng.năm; không còn chấm `primary` và dòng "Thứ Tư, 25/11/2026 · Hôm nay"; Thu/Chi theo `income-text` / `expense-text` của cặp màu Người dùng chọn (Story 13.1 khi có), không phải màu cố định (UX-DR425, FR-25)
**And** lề phải của tiêu đề bằng padding của `transaction-row` nên mép phải của tổng ngày thẳng với mép phải số tiền của các hàng bên dưới (có widget test so toạ độ mép phải); ngày bắt đầu tuần (Story 4.1) không ảnh hưởng chip (UX-DR425)

**Given** S26 hoặc S27 ở cách xem Ngày
**When** hiển thị một nhóm ngày
**Then** dùng cùng tiêu đề (biến thể Tài khoản tiền): cụm trái như trên; bên phải Tiền vào / Tiền ra của Tài khoản tiền đó; dòng "Số dư cuối ngày: X" `body-sm` dưới tiêu đề (âm: `expense-text`); `_DayHeading` riêng của `account_detail_screen.dart` được thay bằng biến thể này, không còn hai cách vẽ tiêu đề ngày (UX-DR425, FR-7)

**Given** bề rộng 320 đến 1600 và cỡ chữ 100%, 130%, 200%
**When** đặt tiêu đề ngày
**Then** cụm tổng xuống dòng dưới cụm trái khi không vừa và vẫn căn phải; số ngày, chip, tháng.năm, "Hôm nay" và số tiền không bị cắt, không tràn; chip giãn theo chữ; `layout_stress_test` có ca cho tiêu đề ngày ở Sổ và S26 (UX-DR425, NFR-11)

**Given** Thành viên được ghi (Chủ hộ, Người ghi không tạm khoá) ở Sổ › Ngày (S13), S26 hoặc S27
**When** chạm bất kỳ đâu trên tiêu đề ngày, hoặc tiêu điểm ở tiêu đề rồi nhấn Enter/Space
**Then** S11 mở qua `openRecordForm` (compact/medium: màn toàn phần; expanded: `record-form-panel`) ở tab Chi, `occurred_on` = ngày của tiêu đề, `occurred_at` = ngày đó với giờ phút hiện tại trên máy (chỉ để sắp xếp; ngày lưu không suy ra từ `occurred_at`); mọi trường sửa được; ✕ khi chưa đổi gì đóng ngay, không hỏi "Bỏ Giao dịch này?" (UX-DR426, FR-11, FR-14, FR-25)
**And** có icon `add_circle` 20 `primary` ở cuối cụm trái (ngay sau tháng.năm / "Hôm nay"), không đẩy cột tổng khỏi thẳng hàng `[Vuong xác nhận 08/12: vị trí icon]`; hover và lúc nhấn nền `surface-container-low` bo `rounded.md`; tiêu điểm bàn phím là `focus-ring` quanh cả tiêu đề; vùng chạm ≥ 48 (UX-DR425, UX-DR426)
**And** sau Lưu hoặc đóng không lưu, tiêu điểm về đúng tiêu đề đã mở; Giao dịch mới hiện dưới ngày đó (UX-DR315, UX-DR426)
**And** chạm tiêu đề không mở S15 Ghi chú theo ngày; `day-note-card` (Story 11.3) vẫn ngay dưới tiêu đề và có lối riêng (UX-DR426, UX-DR362)

**Given** Người xem, hoặc Người ghi tạm khoá
**When** xem các tiêu đề ngày
**Then** tiêu đề chỉ là heading: không có icon `add_circle`, không có nền hover, không nhận chạm hay tiêu điểm như nút; Vai trò đổi khi đang mở thì tiêu đề đổi theo ngay, dùng cùng điều kiện "được ghi" với [+] (FR-5, UX-DR426)

**Given** trình đọc màn hình (TalkBack, VoiceOver, trình đọc trên desktop)
**When** tới một tiêu đề ngày
**Then** nó vẫn là heading (nhảy theo heading được) và đọc ngày đủ chữ, không đọc chip viết tắt, rồi tổng: "Thứ Bảy, 28/11/2026, hôm nay. Thu 0 đồng, Chi 392.000 đồng" (S26/S27: Tiền vào, Tiền ra, Số dư cuối ngày); với Thành viên được ghi nó còn là nút với hành động "Ghi giao dịch ngày 28/11/2026" (en "Record a transaction on 28/11/2026" `[Vuong xác nhận 08/12: câu chữ en]`); chip, tháng.năm và icon không đọc riêng; nhãn qua ARB `vi` và `en`; có semantics test cho cả Người ghi và Người xem (UX-DR426, UX-DR311)

**Given** S26 hoặc S27 của Tài khoản tiền A (gồm Quỹ chung, Quỹ riêng của chính mình, thẻ ghi nợ, thẻ tín dụng) mà Thành viên được ghi
**When** mở form từ [+] (compact/medium), "+ Ghi giao dịch" trên sidebar (expanded, Story 4.11) hoặc từ tiêu đề ngày
**Then** S11 mở tab Chi với Tài khoản tiền = A (tiêu đề ngày: thêm ngày đó như trên); đổi sang Thu giữ A; đổi sang Chuyển khoản thì A là Nguồn, Đích để trống; A là thẻ tín dụng thì có trường Trả góp như thường; mở ở nơi khác (Home, Sổ, Báo cáo…) không điền Tài khoản tiền như hiện nay (UX-DR427, FR-7, FR-9, FR-11, FR-14)
**And** A đã ẩn, hoặc là Quỹ đã lưu trữ: không điền A (không ghi mới vào đó được); form mở với Tài khoản tiền mặc định như [+] ở nơi khác, không có thông báo; ngày từ tiêu đề ngày vẫn điền `[Vuong xác nhận 08/12]` (UX-DR427, FR-7, FR-13)
**And** Sổ (S13) đang lọc theo Tài khoản tiền: [+] và tiêu đề ngày không điền Tài khoản tiền, chỉ tiêu đề ngày điền ngày `[Vuong xác nhận 08/12]` (UX-DR427)

**Given** `openRecordForm` và route S11
**When** mở có điền sẵn
**Then** `openRecordForm` nhận thêm tham số tuỳ chọn `date` (`CalendarDay`) và `accountId`, truyền tới `RecordFormPanel` / `RecordFormScreen`; route compact `/transaction/new/<kind>` nhận thêm query trong app `date=YYYY-MM-DD` và `account=<id>` cạnh `from`, `to`, `amount` của Story 7.2 `[Vuong xác nhận 08/12: tên query]`; giá trị không dùng được (ngày sai dạng, Tài khoản tiền không có, đã xoá, đã ẩn, Quỹ riêng của người khác) bị bỏ qua và form mở như thường; có unit test cho `AppRoutes.newTransaction` và cho phần đọc query (UX-DR427, AD-28)
**And** danh sách cho phép của lối vào từ ngoài app (AD-28, Story 12.2) không đổi: bề mặt ngoài app không bao giờ mang `date` hay `account`; cổng của `redirect` (đăng nhập, đồng ý, Hộ, Vai trò, khoá app) áp cho các location này như mọi `/transaction/new/...` (AD-28, FR-5)
**And** mở có điền sẵn theo cùng quy tắc bản nháp với Mẫu và nút "Trả": không mở bản nháp đang giữ trên máy, bản nháp của form này thay nó `[Vuong xác nhận 08/12]`; có widget test (EXPERIENCE §S11 › Bản nháp)

**Given** chế độ sáng và tối, và từng chủ đề màu miễn phí (deepBlue, bigStone, money, indigoM3, sakura) của Story 1.11
**When** dựng tiêu đề ngày
**Then** chip Thứ Bảy và số ngày hôm nay đổi theo chủ đề; chip Chủ nhật giữ tông `error-container` ở mọi chủ đề; `contrast_test` có các cặp chữ chip trên nền chip (Chủ nhật, Thứ Bảy, ngày thường), tháng.năm trên nền màn, icon `add_circle` trên nền màn (≥ 3:1), đạt ≥ 4.5:1 cho chữ ở mọi chủ đề, sáng lẫn tối (DESIGN §Chủ đề màu, UX-DR425)

**Given** test thiết kế đọc frontmatter DESIGN.md (`test/support/design_md.dart`)
**When** chạy
**Then** có test mới (ví dụ thêm vào `test/presentation/book/book_design_md_test.dart` của Story 4.11, hoặc file mới `day_group_header_design_md_test.dart`) so hằng số của `day-group-header` (minHeight, padding, cỡ icon, typography và màu theo khoá) với frontmatter; `dayGroupMarkerSize` và chỗ dùng nó (`day_group_header.dart`, `account_detail_screen.dart`) bị bỏ; `design_tokens_test.dart` vẫn qua không sửa (84 màu, 13 typography); test hiện có cập nhật theo chữ mới: `book_screen_test.dart` (tìm chữ tiêu đề, vị trí), `book_calendar_test.dart`, `account_detail_screen_test.dart` ("a day heading reads as one sentence"), `record_transfer_prefill_test.dart` vẫn qua; thêm test cho `dayHeadingText` / nhãn đọc mới và cho chip theo thứ (UX-DR425)

**Given** golden test
**When** chạy
**Then** golden Windows chụp lại trong story, golden Linux ở bước QA của epic: ít nhất `book_day_compact`, `account_detail_compact`; thêm golden `book_day_compact_dark`, một golden S27 (`credit_card_detail_compact`), một golden S26 expanded (`account_detail_expanded`) và một golden Sổ ở chủ đề không mặc định (ví dụ sakura) có đủ chip Chủ nhật, Thứ Bảy, ngày thường và hôm nay; `book_table_expanded` không đổi (S14 không có tiêu đề ngày)

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng Sổ và Tài khoản tiền
**Then** có bước: Sổ › Ngày chạm tiêu đề của một ngày cũ → S11 tab Chi với ngày đó → Lưu → Giao dịch nằm dưới ngày đó; mở S26 của một Tài khoản tiền, chạm [+] → S11 đã chọn Tài khoản tiền đó, đổi sang Chuyển khoản thì nó là Nguồn; chạm tiêu đề ngày ở S26 → có cả ngày và Tài khoản tiền; với Người xem tiêu đề không mở form; `takeScreenshot` ở Sổ › Ngày (tiêu đề mới) và S11 đã điền sẵn; các bước cũ tìm `DayGroupHeader` (`header.day`) vẫn chạy

**Thứ tự làm Story 4.13–4.19 (bố cục gọn, Sprint Change Proposal 08/12/2026).** Bảy story dưới đây đến từ rà soát UX 08/12/2026 (`ux-reviews/ux-review-2026-12-08.md`, Vuong duyệt) và [sprint-change-proposal-2026-12-08-lean-ux.md](sprint-change-proposal-2026-12-08-lean-ux.md). Làm ngay sau Story 4.12, trước Epic 11, theo đúng thứ tự số: 4.13 dựng `day-group`, `summary-strip`, `scope-note` mà 4.14–4.18 dùng lại; 4.19 đổi điều hướng sau cùng để các story trước không phải chụp golden hai lần. Story chỉ đổi cách bày; không đổi quy tắc tính, quyền hay dữ liệu: `ledgerVisibility`, `balanceContribution`, các hàm tổng của `domain/` và Rules giữ nguyên. Không token màu, chữ, khoảng cách, bo góc hay bóng mới (`design_tokens_test.dart` vẫn 42 + 42 màu, 13 typography, 13 spacing, 6 rounded, 7 + 7 elevation). Mockup HTML cũ không vẽ lại; DESIGN.md và EXPERIENCE.md thắng.

### Story 4.13: Danh sách Giao dịch gom theo ngày và thẻ tổng gọn

As a Chủ hộ hoặc Người ghi,
I want danh sách Giao dịch gom thành khối theo ngày với mỗi Giao dịch một hàng gọn, và thẻ tổng chỉ cao một hàng,
So that một màn điện thoại cho tôi thấy gấp đôi số Giao dịch như Money Manager mà vẫn đọc rõ con số.

**Acceptance Criteria:**

**Given** cách xem Ngày của Sổ (S13, cả danh sách ngày dưới Lịch và danh sách kết quả tìm/lọc), S26, S27 ở mọi cỡ cửa sổ
**When** hiển thị các Giao dịch của một ngày
**Then** chúng nằm trong một khối `day-group`: nền `surface-container-lowest`, bo `rounded.md`, bóng `level-1-row`, tiêu đề ngày của Story 4.12 ở đầu khối (vẫn chạm để ghi với Thành viên được ghi), rồi `day-note-card` khi có (Story 11.3), rồi các hàng cách nhau bằng đường 1px `outline-variant` thụt trái 64; các khối cách nhau `space-sm`; Carry-over (Story 4.4) nằm ngoài khối, trên khối ngày đầu (UX-DR430, UX-DR425, FR-25)
**And** Home › "Giao dịch gần đây" là một khối `day-group` không có tiêu đề ngày, giờ ở tầng 2 thay bằng ngày ngắn khi không phải hôm nay (UX-DR430)
**And** khối và đường kẻ là trang trí (không đọc, không nhận tiêu điểm); mỗi hàng vẫn đọc thành một câu như Story 3.10 (UX-DR311)

**Given** một `transaction-row` trong khối
**When** dựng hàng
**Then** hàng không còn nền, bo góc hay bóng riêng; padding `space-sm-md space-md`, minHeight 56, icon Danh mục 36 trong vòng tròn `surface-container-high`; tầng 1: tên Danh mục (Chuyển khoản: "Nguồn → Đích") `label-lg` · ghi chú `body-md` `on-surface-variant` cắt một dòng · tag/pill · số tiền `currency-body` đậm 600 căn phải; tầng 2: "Tài khoản tiền • Người tạo • giờ" `body-sm` `on-surface-variant` (UX-DR430, UX-DR48)
**And** ở cỡ chữ 130% trở lên, ghi chú xuống tầng riêng và được xuống dòng, số tiền không bị cắt; ở 200% hàng cao lên theo chữ, không tràn (NFR-11)
**And** các biến thể giữ nguyên ý: Chuyển khoản (icon `swap_horiz`, số tiền `transfer`), Giao dịch điều chỉnh, Giao dịch chờ đồng bộ (`pending-pill`), bị từ chối (vạch `error` 4px bên trái của hàng, trong khối), Quỹ riêng của người khác (Story 6.x), tag "Không tính vào tổng"; key và finder cũ của hàng giữ nguyên (UX-DR48, UX-DR430)

**Given** Sổ ở cách xem Ngày, Lịch, Tuần, Tháng hoặc Tổng kết (không có ở Notes)
**When** hiển thị tổng của khoảng đang xem
**Then** là một `summary-strip` một hàng: nền `surface-container-low`, bo `rounded.md`, minHeight 56, ba ô Thu · Chi · Còn lại (nhãn `label-md` `on-surface-variant`, số `currency-body` `income-text` / `expense-text` / `on-surface`), không lặp lại dải ngày đã có ở period-selector; ở Ngày, Lịch, Tổng kết, Còn lại gồm Carry-over khi bật (HV-9); Tuần, Tháng thì không (UX-DR428, FR-25)
**And** thẻ tổng to cũ của Sổ (Story 4.1, 4.4) không còn; Tổng kết vẫn có phần chi tiết của Story 4.4 dưới dải (UX-DR428)
**And** khi đang tìm hoặc lọc, dải là "Tổng của kết quả": Thu · Chi · Còn lại của kết quả (không Carry-over) và dòng "N Giao dịch khớp" `body-sm`; "Chọn tất cả kết quả" (Story 11.2) sẽ đặt cạnh dòng này (UX-DR428, FR-25)
**And** ở cỡ chữ ≥ 130% ba ô xếp dọc thành ba hàng "nhãn · số", không cắt số (UX-DR428, NFR-11)
**And** trình đọc màn hình đọc dải thành một nhóm: "Thu kỳ này 12.500.000 đồng, Chi kỳ này 8.240.000 đồng, Còn lại 4.260.000 đồng", rồi câu phạm vi đầy đủ (UX-DR428, UX-DR311)

**Given** mọi thẻ hay dải tổng mà FR-13, FR-24, FR-50 buộc ghi phạm vi: Period card ở Home, dải của Sổ, "Tổng của kết quả", dải của Báo cáo (Story 4.16), Xu hướng, Ngân sách, thẻ tóm tắt S14
**When** hiển thị chú thích phạm vi
**Then** là một `scope-note`: một dòng `body-sm` `on-surface-variant` "Không gồm Chuyển khoản, Quỹ riêng người khác" (en "Excludes transfers, others' private funds"; Ngân sách: "Không gồm Quỹ riêng người khác" / "Excludes others' private funds") và nút ⓘ `info` 20 với vùng chạm 48, nhãn đọc "Giải thích con số" (UX-DR429, FR-13, FR-24, FR-50)
**And** nhãn đọc của dòng là câu đầy đủ: "Không gồm Chuyển khoản nội bộ, trừ Chuyển khoản tính như Chi. Không gồm Quỹ riêng của người khác." (dùng lại các chuỗi ARB `homePeriodScope…` hiện có); dòng luôn hiện, không phụ thuộc Hộ có Quỹ riêng hay không (UX-DR429, FR-13)
**And** chạm ⓘ mở `bottom-sheet` (expanded: hộp thoại) "Con số này gồm gì" với các câu đầy đủ đó + "Phí chuyển khoản tính là Chi."; khi "Loại Giao dịch điều chỉnh" đang bật (Story 4.16) có thêm dòng "Đã loại Giao dịch điều chỉnh."; đóng trả tiêu điểm về ⓘ (UX-DR429, UX-DR376)
**And** widget tổng (S39, Epic 12) không dùng thành phần này; giữ câu của HV-14 (UX-DR429)

**Given** Home
**When** hiển thị Period card
**Then** biến thể gọn: dòng đầu "Kỳ này · 05/11 – 04/12/2026 · Ngày 24/30" `label-lg` là heading "Kỳ này" của Home; Còn lại `currency-display`; hai ô Thu, Chi không có icon; `scope-note` ở chân; thẻ cao không quá khoảng 180 ở 360 × 800, cỡ chữ 100% (UX-DR431, UX-DR73, UX-DR124)
**And** heading "Kỳ này" vẫn nhảy tới được bằng trình đọc màn hình; nhãn Kỳ tĩnh, không có period-selector như trước (UX-DR311)

**Given** `period-selector` ở Sổ, Báo cáo, S14, S26
**When** hiển thị
**Then** không còn dòng chú thích "Kỳ bắt đầu ngày 5" dưới khoảng; dòng đó chuyển vào sheet "Khoảng báo cáo" làm dòng phụ của hàng "Tháng (Kỳ)" (UX-DR431, UX-DR81, FR-23)

**Given** chế độ sáng và tối, và từng chủ đề màu miễn phí (deepBlue, bigStone, money, indigoM3, sakura)
**When** dựng khối ngày, hàng, dải và `scope-note`
**Then** màu lấy từ `ColorScheme` của chủ đề; đường kẻ `outline-variant` thấy được trên `surface-container-lowest`; `contrast_test` có cặp nhãn dải trên `surface-container-low`, chữ `scope-note` trên nền màn và icon ⓘ (≥ 3:1), đạt ≥ 4.5:1 cho chữ ở mọi chủ đề, sáng lẫn tối; không mã hex (`color_literal_scan_test` vẫn qua) (DESIGN §Chủ đề màu)

**Given** test thiết kế đọc frontmatter DESIGN.md (`test/support/design_md.dart`)
**When** chạy
**Then** có test so hằng số của `transaction-row` (minHeight 56, padding, leadingIconSize 36, tiers 2), `day-group`, `summary-strip`, `scope-note` và `summary-card` biến thể Home với frontmatter; hằng số cũ (minHeight 64, icon 40, bóng hàng) bị bỏ cùng test dùng chúng; `design_tokens_test.dart` vẫn qua không sửa; cập nhật `transaction_row_test.dart`, `book_summary_test.dart`, `book_screen_test.dart`, `home_body_test.dart`, `account_detail_screen_test.dart`, `book_period_selector_test.dart`; `layout_stress_test` có ca cho hàng, khối và dải ở 100%, 130%, 200% (UX-DR428–UX-DR431)

**Given** golden test
**When** chạy
**Then** golden Windows chụp lại trong story, golden Linux ở bước QA của epic: `book_day_compact`, `book_day_compact_dark`, golden Sổ sakura của Story 4.12, `account_detail_compact`, `account_detail_expanded`, `credit_card_detail_compact`, `home_templates_compact`, `home_offline_compact`, golden Home tối của Story 4.11, `shell_compact`, `shell_expanded`, `budget_tab_compact`; thêm `book_day_compact_200` (cỡ chữ 200%) và `book_calendar_compact`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng Sổ
**Then** có bước: Sổ › Ngày thấy các khối ngày và dải Thu · Chi · Còn lại; chạm ⓘ mở "Con số này gồm gì" rồi đóng; tìm một từ khoá thì dải thành "Tổng của kết quả" có "N Giao dịch khớp"; `takeScreenshot` ở Sổ › Ngày và Home; các bước cũ tìm hàng theo key vẫn chạy

### Story 4.14: Đầu Sổ ghim gọn trên điện thoại và máy tính

As a Chủ hộ hoặc Người ghi,
I want đầu Sổ chỉ gồm vài hàng thấp và luôn ở trên khi tôi cuộn, còn bộ lọc gom vào một nút,
So that tôi thấy Giao dịch ngay trên màn đầu mà vẫn đổi khoảng, tìm và lọc được bất kỳ lúc nào.

**Acceptance Criteria:**

**Given** Sổ (S13) ở compact/medium, mọi cách xem trừ Notes
**When** hiển thị đầu Sổ
**Then** là `book-toolbar` ba hàng: hàng 1 `view-switcher`; hàng 2 `period-selector` + nút 🔍 (`search`, nhãn đọc "Tìm Giao dịch") + nút Bộ lọc (`filter_list`, nhãn đọc "Bộ lọc", khi đang lọc có huy hiệu số `label-sm` `on-primary` trên `primary` và đọc "Bộ lọc, đang lọc 2 điều kiện"); hàng 3 `summary-strip` (Story 4.13); dưới nó chỉ có chip của trường đang lọc (UX-DR432, FR-25)
**And** ở 360 × 800, cỡ chữ 100%, không lọc: đầu Sổ cao không quá 180 và tiêu đề ngày đầu tiên bắt đầu không thấp hơn y = 260 (UX-DR432)
**And** khi cuộn danh sách, đầu Sổ ghim ở trên (nền `surface`); nếu đầu Sổ cao hơn 40% chiều cao cửa sổ (chữ lớn, màn ngang) thì nó cuộn theo nội dung, không ghim `[ASSUMPTION]`; phần tử nhận tiêu điểm luôn được cuộn ra khỏi vùng ghim (UX-DR432, UX-DR249)

**Given** nút 🔍
**When** chạm
**Then** ô tìm mở thành một hàng dưới hàng 2 và nhận tiêu điểm; ✕ trong ô xoá chữ; nút "Đóng tìm" hoặc Back đóng ô và bỏ từ khoá; tìm vẫn gồm ghi chú Giao dịch (và Ghi chú theo ngày khi có Story 11.3); ô tìm đang có chữ thì vẫn mở khi đổi cách xem (UX-DR432, FR-25)

**Given** nút Bộ lọc
**When** chạm
**Then** mở `bottom-sheet` "Bộ lọc" có sáu hàng theo thứ tự FR-25: Loại · Danh mục · Tài khoản tiền · Quỹ · Người tạo · Tag, mỗi hàng "tên · giá trị đang chọn" mở đúng menu chọn của trường như chip cũ (Story 4.5); chân sheet "Xoá bộ lọc" và "Xong"; điều kiện áp ngay khi chọn, kết quả AND như cũ (UX-DR432, FR-25)
**And** sau khi đóng, mỗi trường đang lọc có một `filter-chip-active` dưới đầu Sổ với ✕ "Xoá bộ lọc <trường>"; trường chưa lọc không có chip; Sổ mở từ chỗ khác với bộ lọc sẵn (ví dụ từ Báo cáo) hiện đúng chip và huy hiệu (UX-DR432, UX-DR247)

**Given** Book (S14) ở expanded
**When** hiển thị đầu trang
**Then** một hàng: `period-selector` · ô tìm (rộng 320, luôn hiện) · nút "Bộ lọc (n)" (`button-secondary`, mở popover cùng sáu trường) · `book-header-actions` của Story 4.11 ở cuối; chip đang lọc ở hàng dưới (chỉ khi có); rồi `summary-strip` hoặc thẻ tóm tắt theo Tài khoản tiền (Story 4.6) **trên** hàng tiêu đề bảng; không còn dải "Tổng của kết quả" ở chân bảng (UX-DR433, UX-DR244)
**And** hàng tiêu đề của `book-table` dính ở trên khi cuộn; ở 1280 × 800, cỡ chữ 100%, không lọc: hàng tiêu đề bảng không thấp hơn y = 220 và thấy ít nhất 10 hàng (UX-DR433)
**And** thứ tự Tab: link bỏ qua → `book-header-actions` → khoảng → ô tìm → "Bộ lọc (n)" → chip đang lọc (mỗi chip rồi ✕ của nó) → dải tổng / thẻ theo Tài khoản tiền → thanh chọn nhiều (khi có) → bảng; popover Bộ lọc: ↑/↓ giữa trường, Enter mở menu, Esc đóng lớp trong cùng và trả tiêu điểm về chỗ đã mở (UX-DR244, UX-DR247)

**Given** chế độ sáng và tối, các chủ đề màu miễn phí, cỡ chữ 100%, 130%, 200%
**When** dựng đầu Sổ
**Then** màu theo `ColorScheme`; huy hiệu `on-primary` trên `primary` đạt ≥ 4.5:1 ở mọi chủ đề; ở 200% hàng 2 xuống dòng (khoảng một dòng, hai nút một dòng), không cắt; `layout_stress_test` có ca cho đầu Sổ compact và hàng đầu S14 (NFR-11, DESIGN §Chủ đề màu)

**Given** test
**When** chạy
**Then** có test so hằng số `book-toolbar` với frontmatter DESIGN.md; cập nhật `book_filter_test.dart`, `book_search_test.dart` (hoặc tên tương đương), `book_screen_test.dart`, `book_table_test.dart`; widget test cho huy hiệu số, sheet Bộ lọc, đóng tìm bằng Back, và việc không ghim khi đầu Sổ quá cao; golden Windows trong story, Linux ở QA: `book_day_compact`, `book_table_expanded`, thêm `book_filter_active_compact` và `book_table_filtered_expanded`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng lọc và tìm
**Then** có bước: chạm Bộ lọc → chọn Danh mục → Xong → chip Danh mục và huy hiệu "1" hiện, danh sách lọc đúng; chạm 🔍 → gõ từ khoá → kết quả; Back đóng tìm; trên expanded "Bộ lọc (1)" mở popover; `takeScreenshot` ở đầu Sổ đang lọc (compact) và Book expanded; các bước lọc cũ của Story 4.5 đổi sang đi qua sheet

### Story 4.15: Home sắp theo việc hay làm

As a Chủ hộ hoặc Người ghi,
I want Home đặt Giao dịch gần đây lên trên và thu gọn Số dư, trên máy tính chia hai cột,
So that mở app là thấy ngay mình vừa ghi gì và ghi tiếp được, không phải cuộn qua danh sách tài khoản.

**Acceptance Criteria:**

**Given** Home ở compact/medium
**When** hiển thị
**Then** thứ tự: dải offline / dòng "N Giao dịch chờ đồng bộ" → Period card gọn (Story 4.13) → banner "Đề xuất từ AI" khi có (Epic 14) → heading "Ghi nhanh" + ba nút của Story 4.11 → "Mẫu giao dịch" → "Giao dịch gần đây" (5 hàng trong một khối `day-group`, "Xem tất cả trong Sổ") → "Số dư"; heading phần là `label-lg` `on-surface-variant` (chữ giữ như Story 4.11), các phần cách nhau `space-md` (UX-DR434, UX-DR124)
**And** ở 360 × 800, cỡ chữ 100%, Hộ có Mẫu: thấy ít nhất 3 hàng của "Giao dịch gần đây" trên màn đầu không cuộn (UX-DR434)
**And** Người xem không có "Ghi nhanh" (như cũ); thứ tự còn lại giữ (FR-5)

**Given** phần "Số dư" ở Home
**When** hiển thị
**Then** mỗi nhóm Tài khoản tiền một hàng `account-group-header` (tên nhóm + tổng nhóm, âm có `−` và chữ Chi), mặc định thu gọn; chạm mở nhóm ngay tại chỗ (các `account-card` của nhóm), đọc "đã mở"/"đã thu gọn"; cuối phần: tổng và link "Xem Tài khoản tiền" (→ S24; từ Story 4.19 là tab Tài khoản); nhóm "Đã ẩn" không hiện ở Home; quy tắc tổng, "Tính vào tổng" và Quỹ riêng giữ như Story 3.4 (UX-DR434, FR-7, FR-13)
**And** trạng thái thu gọn ở Home lưu theo Người dùng nhưng riêng với S24 `[ASSUMPTION]` (dùng `collapsed_groups_repository` với khoá phạm vi `home`) (UX-DR434, FR-7)

**Given** Home ở expanded
**When** bề rộng vùng nội dung ≥ 960 `[ASSUMPTION]`
**Then** hai cột tỉ lệ 7 : 5 cách nhau `space-lg`, nội dung tối đa 1200 căn giữa: cột trái Period card, Ghi nhanh, Mẫu, Giao dịch gần đây; cột phải Số dư với các nhóm mặc định mở `[ASSUMPTION]`; dưới 960 về một cột như compact (giới hạn 680) (UX-DR435)
**And** thứ tự đọc và Tab: hết cột trái rồi cột phải (UX-DR244)
**And** các màn một cột khác ở expanded giữ cột đọc 680; Book (S14) và Báo cáo dùng tối đa 1200 (UX-DR435)

**Given** cỡ chữ 130% và 200%
**When** dựng Home
**Then** không cắt, không tràn; ở expanded với 200% nếu cột phải hẹp hơn 320 thì về một cột; `layout_stress_test` có ca cho Home compact và hai cột (NFR-11)

**Given** test
**When** chạy
**Then** có test so hằng số `page-layout` (1200, 680, 7fr 5fr, 960) với frontmatter DESIGN.md; hằng số bề rộng trong `window_class` (hoặc nơi đang giữ 680) đọc cùng chỗ; cập nhật `home_body_test.dart` (thứ tự phần, nhóm thu gọn), test số dư Home; golden Windows trong story, Linux ở QA: `home_templates_compact`, `home_offline_compact`, Home tối của Story 4.11, `shell_expanded`; thêm `home_expanded`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng Home
**Then** có bước: sau khi ghi một Giao dịch, nó là hàng đầu của "Giao dịch gần đây"; chạm một nhóm ở "Số dư" mở nhóm; "Xem Tài khoản tiền" mở S24; `takeScreenshot` ở Home compact và Home expanded hai cột

### Story 4.16: Báo cáo và Ngân sách: số liệu lên trước

As a Chủ hộ,
I want tab Báo cáo và Ngân sách đặt biểu đồ và con số lên đầu, nút cài đặt gom vào menu,
So that mở Báo cáo là thấy ngay tiền đi đâu, không phải cuộn qua thẻ to và công tắc.

**Acceptance Criteria:**

**Given** Báo cáo › tab Báo cáo (S16) ở mọi cỡ cửa sổ
**When** hiển thị
**Then** thứ tự: `primary-tabs` → `period-selector` → `summary-strip` Thu · Chi · Còn lại + `scope-note` (Story 4.13) → `segmented-tabs` Danh mục · Tài khoản tiền · Quỹ · Người tạo → biểu đồ → danh sách chi tiết; không còn thẻ tóm tắt to và heading chữ "Tóm tắt" (heading "Tóm tắt" vẫn có trong semantics của dải) (UX-DR436, UX-DR311, FR-24)
**And** ở 360 × 800, cỡ chữ 100%: đỉnh biểu đồ không thấp hơn y = 320 (UX-DR436)

**Given** tab Danh mục của S16
**When** chọn xem Chi hay Thu
**Then** ô Chi và ô Thu của `summary-strip` là hai nút chọn loại (một trong hai luôn được chọn, mặc định Chi; ô được chọn có vạch dưới 3px `primary`, đọc "Chi, đã chọn"); Còn lại không chọn được; bộ chuyển Chi · Thu riêng cũ (Story 4.6) không còn; ở tab Tài khoản tiền, Quỹ, Người tạo hai ô chỉ là số (UX-DR436, FR-24)
**And** key của bộ chuyển cũ chuyển sang hai ô để test cũ tìm được (đổi tên trong test nếu cần, ghi rõ trong spec)

**Given** thanh trên của Báo cáo (cả ba tab)
**When** hiển thị
**Then** có menu ⋮ (nhãn đọc "Tuỳ chọn báo cáo") gồm "Xuất" (thay nút Xuất riêng hiện có) và mục có dấu check "Loại Giao dịch điều chỉnh khỏi Thu/Chi" (đọc "đã bật"/"đã tắt"); công tắc cũ dưới thẻ tóm tắt (Story 4.7) không còn; phạm vi và cách lưu giữ như Story 4.7: áp cho tóm tắt, breakdown, Xu hướng và thực chi Ngân sách, theo phiên xem `[ASSUMPTION]`; khi bật, `scope-note` có thêm dòng "Đã loại Giao dịch điều chỉnh" (UX-DR437, UX-DR376, FR-8, FR-24)
**And** Người xem có "Xuất" nếu Story 5.1 cho phép như hiện nay; mục loại Giao dịch điều chỉnh có với mọi Vai trò như công tắc cũ (FR-5)

**Given** Báo cáo › tab Ngân sách (S18), Chủ hộ
**When** hiển thị
**Then** nút chữ "Sửa" (`button-text`, nhãn đọc "Sửa Ngân sách") ở cuối hàng `period-selector`, thay nút lớn "Sửa Ngân sách" đầu màn của Story 10.1; chạm mở đúng luồng chọn Danh mục như cũ; Người ghi, Người xem không có nút (không để khoảng trống); thanh tổng Ngân sách và `scope-note` "Không gồm Quỹ riêng người khác" ngay dưới; ở 360 × 800 dòng Ngân sách đầu tiên không thấp hơn y = 260 (UX-DR437, FR-26)
**And** trạng thái trống ("Chưa đặt Ngân sách") vẫn có nút đặt Ngân sách trong `empty-state` cho Chủ hộ (FR-26)

**Given** tab Xu hướng (S17)
**When** hiển thị
**Then** dùng `scope-note` thay câu phạm vi dài; còn lại không đổi (UX-DR429)

**Given** chế độ sáng và tối, các chủ đề màu miễn phí, cỡ chữ 100%, 130%, 200%
**When** dựng
**Then** vạch chọn `primary` thấy được trên `surface-container-low` (≥ 3:1) ở mọi chủ đề, sáng lẫn tối, có `contrast_test`; ở ≥ 130% dải xếp dọc, ô Chi/Thu vẫn chọn được; `layout_stress_test` có ca cho S16 và S18 (NFR-11)

**Given** test
**When** chạy
**Then** cập nhật `reports_screen_test.dart` (thứ tự, ô chọn loại), test công tắc điều chỉnh (chuyển sang menu ⋮), `budget_tab_test.dart` (nút "Sửa"), test Xuất; key cũ cho test ở bước QA giữ được nếu có thể (`budget-limit` của E2E Epic 10 giữ); golden Windows trong story, Linux ở QA: golden S16 hiện có, `budget_tab_compact`, thêm `reports_category_compact_dark`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng Báo cáo và Ngân sách
**Then** có bước: mở Báo cáo, chạm ô Thu → danh sách Danh mục Thu; mở ⋮ bật "Loại Giao dịch điều chỉnh" → dải đổi số và `scope-note` có dòng "Đã loại…"; tab Ngân sách Chủ hộ chạm "Sửa"; với Người xem không có "Sửa"; `takeScreenshot` ở S16 và S18; các bước Epic 10 đổi sang nút "Sửa"

### Story 4.17: Chi tiết và form Giao dịch gọn

As a Chủ hộ hoặc Người ghi,
I want chi tiết Giao dịch có Sửa, Sao chép, Xoá ngay trên thanh trên, và form ghi tự mở bảng Danh mục khi tôi gõ xong số tiền,
So that sửa hay ghi một khoản ít chạm hơn, giống Money Manager.

**Acceptance Criteria:**

**Given** S12 Chi tiết Giao dịch mà người xem được sửa
**When** hiển thị
**Then** thanh trên: quay lại → tiêu đề → nút icon Sửa (`edit`, đọc "Sửa Giao dịch") → Sao chép (`content_copy`, đọc "Sao chép Giao dịch"; chỉ khi đã có Story 11.1, trước đó không có ô) → Xoá (`delete`, đọc "Xoá Giao dịch"); các nút Sửa/Xoá lớn ở chân màn (Story 3.10–3.12) không còn; Xoá vẫn hỏi `confirm-dialog` và vẫn là xoá mềm như cũ; chạm hàng ở danh sách vẫn mở S12 (Vuong chốt 08/12/2026) (UX-DR438, FR-14, FR-15, FR-51)
**And** dòng "Người sửa cuối" bị bỏ khỏi S12; người sửa và lúc sửa vẫn xem được trong Lịch sử sửa (Story 3.11) (UX-DR438, FR-15)
**And** quyền như cũ: Người xem, Người ghi tạm khoá, Giao dịch không được sửa (Quỹ riêng của người khác, Giao dịch bị từ chối đã khoá…) không có nút tương ứng, không để khoảng trống; Vai trò đổi khi đang mở thì nút đổi theo ngay (FR-5, FR-13)
**And** ở expanded (S12 trong ngăn bên/hộp thoại) cùng ba nút ở thanh đầu của ngăn; thứ tự đọc như trên (UX-DR438)

**Given** S11 ở tab Chi hoặc Thu
**When** hiển thị các trường
**Then** thứ tự: số tiền → Danh mục → Tài khoản tiền → Ghi chú (+ chip Tag, Ảnh) → Ngày giờ → trường điều kiện; tab Chuyển khoản: số tiền → Nguồn → ⇄ → Đích → Ghi chú → Ngày giờ → Phí → (Tỷ giá, Số tiền đích); thứ tự Tab và thứ tự đọc theo cùng thứ tự (UX-DR439, FR-14)

**Given** S11 tab Chi hoặc Thu, Danh mục còn trống, mở mới (không từ Mẫu, Sao chép, sửa, hay điền sẵn có Danh mục)
**When** người dùng gõ xong số tiền: chạm "Xong" trên thanh của bàn phím số (thay nút "Ẩn bàn phím số" ở S11; vẫn ẩn bàn phím), hoặc nhấn Enter hay Tab trong ô số tiền bằng bàn phím vật lý (cả `record-form-panel`), và số tiền hợp lệ, khác 0
**Then** `picker-sheet` Danh mục tự mở, một lần cho mỗi lần mở form; chọn xong sheet đóng và tiêu điểm tới trường bắt buộc còn trống kế tiếp, không còn thì tới Lưu; đóng sheet không chọn thì tiêu điểm về ô Danh mục và không tự mở lại (UX-DR439, FR-14, FR-16)
**And** không tự mở khi: Danh mục đã có, tab Chuyển khoản, số tiền trống/lỗi/bằng 0, người dùng tự chạm một trường khác trước khi gõ xong, hoặc `MediaQuery.accessibleNavigation` là true (TalkBack, Switch Access; VoiceOver khi có app iOS) (UX-DR439)
**And** trên web không biết trình đọc màn hình có bật hay không: sheet tự mở vẫn là hộp thoại giữ tiêu điểm, tiêu đề được đọc, "Đóng" trả tiêu điểm về ô Danh mục (giới hạn đã biết, ghi trong spec) `[ASSUMPTION]` (UX-DR439)
**And** không có cài đặt bật/tắt (Vuong chốt 08/12/2026) (UX-DR439)

**Given** `picker-sheet` biến thể Danh mục ở compact/medium
**When** mở (tự mở hay chạm)
**Then** cao ban đầu ≥ 60% chiều cao màn, kéo lên toàn màn được; có ô tìm ở đầu khi loại đó có hơn 12 Danh mục (tìm theo tên cha và con, không phân biệt dấu); lưới cha → danh sách con như cũ (UX-DR439, FR-12)

**Given** chế độ sáng và tối, các chủ đề màu miễn phí, cỡ chữ 100%, 130%, 200%
**When** dựng S12 và S11
**Then** ba nút thanh trên không bị đẩy ra ngoài ở 200% (tiêu đề cắt bằng dấu …, nút giữ); màu theo `ColorScheme`; `layout_stress_test` có ca cho thanh trên S12 (NFR-11)

**Given** test
**When** chạy
**Then** cập nhật `transaction_detail_screen_test.dart` (nút thanh trên, không còn "Người sửa cuối"), `record_form_screen_test.dart` (thứ tự trường, Tab), thêm widget test tự mở: mở khi gõ xong, không mở khi có Danh mục, Chuyển khoản, số 0, `accessibleNavigation` true, chạm trường khác; một lần mỗi form; test picker cao ≥ 60% và ô tìm > 12; golden Windows trong story, Linux ở QA: golden S12 và S11 hiện có (`transaction_detail_compact`, `record_form_compact` hoặc tên tương đương), thêm `category_picker_compact`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng ghi và sửa
**Then** có bước: [+] → gõ số tiền → "Xong" → bảng Danh mục tự mở → chọn → Lưu; mở S12 → Sửa trên thanh trên → đổi ghi chú → Lưu; S12 → Xoá → xác nhận → Giao dịch vào Thùng rác; `takeScreenshot` ở bảng Danh mục tự mở và S12; các bước cũ chạm nút Sửa/Xoá ở chân S12 đổi sang thanh trên. Phần còn phải kiểm trên máy Money Manager (chạm hàng có mở thẳng form sửa không) ghi trong proposal, không chặn story

### Story 4.18: Tài khoản tiền, Quỹ, Thành viên và Cài đặt gọn

As a Thành viên của Hộ,
I want màn Tài khoản tiền, Quỹ, Thành viên và Cài đặt đưa số dư và nội dung lên trước, nút tạo/sửa lên thanh trên, Cài đặt là danh sách "tên · giá trị",
So that tôi thấy ngay tiền đang ở đâu và đổi một cài đặt chỉ bằng hai chạm.

**Acceptance Criteria:**

**Given** S24 Tài khoản tiền
**When** hiển thị
**Then** đầu màn là `net-worth-chart` thu thành một hàng tóm tắt "Tài sản ròng X · tăng/giảm Y so với Kỳ trước" có chevron; chạm hoặc Enter/Space mở biểu đồ ngay tại chỗ (đọc "đã mở"/"đã thu gọn"), giữ trong phiên `[ASSUMPTION]`; ít hơn 3 Kỳ dữ liệu thì chỉ có hàng tóm tắt, không chevron, nhãn đọc thêm "cần ít nhất 3 Kỳ để có biểu đồ" `[ASSUMPTION]` (UX-DR440, UX-DR129, FR-7, FR-10)
**And** ba nút lớn đầu màn (Tạo Tài khoản tiền, Tạo nhóm, Sắp xếp) chuyển lên thanh trên: "+" (`add`, đọc "Tạo Tài khoản tiền") và ⋮ (Tạo nhóm, Sắp xếp), chỉ Chủ hộ; Người ghi, Người xem không có (UX-DR440, FR-5, FR-7)
**And** ở 360 × 800, cỡ chữ 100%: tiêu đề nhóm đầu tiên không thấp hơn y = 220; nhóm "Đã ẩn (N)" và lối vào Tài khoản tiền đã xoá (G) vẫn ở cuối màn (UX-DR440)

**Given** S26 Chi tiết Tài khoản tiền (gồm Quỹ) và S27 Chi tiết thẻ tín dụng
**When** hiển thị
**Then** thanh trên: "Sửa" (`edit`, mở S25) và ⋮ "Điều chỉnh số dư" (Story 3.13; S27 thêm mục của Story 7.x nếu có), chỉ Vai trò được làm (Chủ hộ; chủ Quỹ riêng với Quỹ của mình, D-1); nội dung: Số dư → bộ chuyển Ngày / Tháng / Năm → `period-selector` → `summary-strip` Tiền vào · Tiền ra · Số dư cuối → khối ngày (Story 4.13); nút lớn cũ không còn; ở 360 × 800 khối ngày đầu không thấp hơn y = 330 (UX-DR440, FR-7, FR-8)
**And** nút ghi (cả lối điền sẵn của Story 4.12) không đổi

**Given** S29 Quỹ và S21 Thành viên & Lời mời
**When** hiển thị
**Then** S29: "+" trên thanh trên (đọc "Tạo Quỹ"; Chủ hộ chọn Chung/Riêng, Người ghi tạo Riêng như cũ); S21: nút `person_add` "Tạo Lời mời" trên thanh trên (Chủ hộ); nút lớn đầu màn cũ không còn; trạng thái trống ("Chưa có Quỹ", chưa có Lời mời) vẫn có nút trong `empty-state` (UX-DR437, FR-4, FR-13)

**Given** S34 Cài đặt
**When** hiển thị
**Then** mỗi cài đặt là một `settings-row`: minHeight 56, tên `body-lg`, giá trị hiện tại `body-md` `on-surface-variant` ở dòng dưới (hoặc căn phải khi vừa), chevron `chevron_right`; nhóm có heading `label-lg` `primary` theo thứ tự của UX-DR173; chạm hàng chọn-một (Ngôn ngữ, Giao diện, Chủ đề màu, Cỡ chữ, thời gian hỏi lại PIN…) mở `bottom-sheet` (expanded: hộp thoại) radio + check, chọn là áp ngay, sheet đóng, tiêu điểm về hàng; hàng công tắc giữ công tắc ở cuối, chạm cả hàng bật/tắt; hàng mở màn con giữ chevron (UX-DR441, UX-DR173)
**And** đọc thành một câu "Ngôn ngữ, Tiếng Việt, nút"; xác nhận cũ cho cài đặt làm tính lại báo cáo giữ nguyên (UX-DR441)
**And** S23 Cài đặt Hộ dùng cùng `settings-row` (UX-DR441)

**Given** chế độ sáng và tối, các chủ đề màu miễn phí, cỡ chữ 100%, 130%, 200%
**When** dựng
**Then** heading nhóm `primary` trên nền màn ≥ 4.5:1 ở mọi chủ đề, có `contrast_test`; ở 200% giá trị xuống dòng dưới tên, không cắt; "+" và ⋮ trên thanh trên không bị đẩy ra ngoài; `layout_stress_test` có ca cho S24, S26, S34 (NFR-11)

**Given** test
**When** chạy
**Then** test so hằng số `settings-row`, `net-worth-chart` (collapsedByDefault, minPeriodsForChart 3) với frontmatter DESIGN.md; cập nhật `money_accounts_screen_test.dart`, `account_detail_screen_test.dart`, `funds_screen_test.dart`, `members_screen_test.dart`, `settings_screen_test.dart`, `household_settings_screen_test.dart`; golden Windows trong story, Linux ở QA: `money_accounts_compact`, `funds_compact`, `account_detail_compact`, `account_detail_expanded`, `credit_card_detail_compact`, `settings_compact`, `members_compact`; thêm `money_accounts_chart_open_compact`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng Tài khoản tiền và Cài đặt
**Then** có bước: S24 chạm hàng tài sản ròng mở biểu đồ; Chủ hộ "+" tạo Tài khoản tiền; S26 "Sửa" mở S25; ⋮ "Điều chỉnh số dư"; Cài đặt chạm "Ngôn ngữ" → chọn English → giao diện đổi ngay → đổi lại; với Người xem không có "+"; `takeScreenshot` ở S24 và S34; các bước cũ chạm nút lớn đổi sang thanh trên

### Story 4.19: Tab Tài khoản ở thanh dưới và nút Hộ và Cài đặt

As a Thành viên của Hộ,
I want tab thứ năm là Tài khoản như Money Manager, còn việc quản lý Hộ và Cài đặt nằm sau nút ⚙ trên thanh trên,
So that số dư các tài khoản chỉ cách một chạm, và các màn ít dùng không chiếm chỗ trên thanh dưới.

**Acceptance Criteria:**

**Given** compact/medium
**When** hiển thị `bottom-nav`
**Then** 5 ô **Trang chủ · Sổ · [+] · Báo cáo · Tài khoản** (en Home · Book · [+] · Reports · Accounts), icon ô Tài khoản `account_balance_wallet` (chọn: `fill: 1`); Người xem 4 ô, không có [+]; tab Hộ không còn (UX-DR442, UX-DR120, UX-DR44, UX-DR182)
**And** tab Tài khoản mở S24 với `segmented-tabs` **Tài khoản tiền · Quỹ** ở đầu (Quỹ là nội dung S29); mọi Vai trò thấy tab (Người xem chỉ đọc); chi tiết Tài khoản tiền, chi tiết thẻ, Tài khoản tiền đã xoá mở trong tab này, bottom-nav giữ Tài khoản đang chọn (UX-DR442, UX-DR126, FR-7, FR-13)

**Given** màn gốc của mọi tab (Trang chủ, Sổ, Báo cáo, Tài khoản) ở compact/medium
**When** hiển thị `top-app-bar`
**Then** cuối thanh có nút icon ⚙ (`settings`, nhãn đọc "Hộ và Cài đặt"), sau các hành động của màn; chạm mở hub **Hộ và Cài đặt** (S20) toàn màn: quay lại + tiêu đề, **không** bottom-nav, không [+] `[ASSUMPTION]`; hub là danh sách `settings-row` theo thứ tự Thành viên & Lời mời · Cài đặt Hộ · Danh mục · Mẫu giao dịch · Giao dịch định kỳ · Thùng rác · Cài đặt, chỉ hiện mục đã có màn như Story 2.x (UX-DR443, UX-DR121, UX-DR41)
**And** các màn con của hub (S21–S23, S30–S35, S41 khi có) cũng không có bottom-nav; quay lại từ hub về đúng tab và vị trí cuộn trước đó (UX-DR443, UX-DR126)
**And** ⚙ có ở mọi Vai trò (Người xem vẫn tới Cài đặt, Thành viên, Thùng rác ở chế độ của mình); mục không dùng được với Vai trò đó ẩn như hiện nay (FR-5)
**And** ở cỡ chữ lớn ⚙ không bị đẩy ra ngoài; chip Vai trò xuống dòng như cũ (UX-DR41, NFR-11)

**Given** expanded
**When** hiển thị `sidebar-nav`
**Then** sau nút "+ Ghi giao dịch" là các mục **Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt** (thay Home · Book · Reports · Money accounts · Funds · Categories · Household & members · Settings); "Hộ và Cài đặt" mở hub S20 trong vùng nội dung và được đánh dấu đang chọn (`aria-current`) khi đang ở hub hay màn con của nó; Mẫu, Định kỳ, Thùng rác không còn nằm dưới Cài đặt (vị trí L đổi) (UX-DR443, UX-DR123, UX-DR138, UX-DR46)
**And** thanh trên expanded không có ⚙ (đã có mục sidebar) (UX-DR443)

**Given** router
**When** đổi điều hướng
**Then** `AppDestination` thay `household` bằng `accounts` (path `/accounts`, đoạn Quỹ `/accounts/funds`, chi tiết `/accounts/<id>`); hub S20 ở `/household` thành route toàn màn ngoài `StatefulShellRoute`, các màn con giữ path `/household/members`, `/household/household-settings`, `/household/categories`, `/household/templates`, `/household/recurring`, `/household/trash`, `/household/settings`… (UX-DR444)
**And** đường cũ chuyển tiếp: `/household/accounts` → `/accounts`, `/household/accounts/<id>` → `/accounts/<id>`, `/household/funds` → `/accounts/funds`; `/home/account/<id>` giữ; link đã lưu, lịch sử trình duyệt và thông báo cũ vẫn tới đúng màn; có unit test cho từng chuyển tiếp (UX-DR444)
**And** danh sách cho phép lối vào từ ngoài app (AD-28: `/transaction/new/<kind>`), widget, thông báo nhắc và lối tắt của Epic 12 không đổi; cổng `redirect` (đăng nhập, đồng ý, Hộ, Vai trò, khoá app) áp cho route mới như mọi route (AD-28, FR-5)
**And** S37 Xoá tài khoản vẫn ≤ 3 chạm từ Home: ⚙ › Cài đặt › Xoá tài khoản (HV-21, CR-10)

**Given** trình đọc màn hình và bàn phím
**When** điều hướng
**Then** ô Tài khoản đọc "Tài khoản, tab 5 trên 5" (Người xem: 4 trên 4), đang chọn đọc "đã chọn"; ⚙ đọc "Hộ và Cài đặt, nút"; ở expanded thứ tự Tab trong sidebar: household-switcher → "+ Ghi giao dịch" → năm mục (UX-DR182, UX-DR244)

**Given** chế độ sáng và tối, các chủ đề màu miễn phí, cỡ chữ 100%, 130%, 200%
**When** dựng thanh dưới, ⚙ và hub
**Then** màu theo `ColorScheme`; nhãn "Tài khoản" ở 130% không cắt (co tối đa 1.3× như `bottom-nav`), ở 200% bottom-nav giữ quy tắc của UX-DR44; `layout_stress_test` có ca cho bottom-nav mới và hub (NFR-11)

**Given** test
**When** chạy
**Then** cập nhật `router_test.dart` (đích, chuyển tiếp, cổng), `shell_test.dart` / `app_shell_test.dart`, `household_hub_screen_test.dart`, `shell_design_md_test.dart` (bottom-nav, sidebar, `hubButtonIcon`), test của mọi màn trong hub mở từ ⚙; golden Windows trong story, Linux ở QA: `shell_compact`, `shell_expanded`, `home_*`, `book_*`, `money_accounts_compact`, `funds_compact`, `settings_compact`, `members_compact`, `categories_compact`, `templates_compact`, `recurring_compact`, `trash_compact`; thêm `hub_compact`, `hub_expanded`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy toàn bộ
**Then** có helper `openHub(tester)` (chạm ⚙ trên compact, mục sidebar trên expanded) thay mọi bước chạm tab Hộ; có bước: chạm tab Tài khoản → S24 → đoạn Quỹ → S29; ⚙ → hub → Danh mục → quay lại → hub → quay lại về đúng tab; mở `/household/accounts` thì tới tab Tài khoản; `takeScreenshot` ở thanh dưới mới, hub compact và sidebar expanded; mọi luồng cũ (Thành viên, Danh mục, Mẫu, Định kỳ, Thùng rác, Cài đặt, Nhập, Xoá tài khoản) vẫn qua sau khi đổi đường đi

### Story 4.20: Ghi nhanh ba ô đều nhau và Sổ rõ hơn ở chế độ tối

As a Chủ hộ hoặc Người ghi,
I want "Ghi nhanh" ở Home là ba ô bằng nhau Chi · Thu · Chuyển, và danh sách Giao dịch tách rõ khỏi nền ở chế độ tối,
So that tôi chạm đúng loại ngay mà không đọc nhầm thành bộ lọc, và đọc Sổ buổi tối không bị nhoè.

*Nguồn: Sprint Change Proposal 10/12/2026 (Vuong chốt phương án A ngày 10/12/2026). Money Manager parity: không áp dụng — Home "Ghi nhanh" và bề mặt khối ngày ở chế độ tối là cách vẽ riêng của OurMoney.*

**Acceptance Criteria:**

**Given** Home của Thành viên được ghi (Chủ hộ, Người ghi không bị tạm khoá), compact hoặc medium
**When** hiển thị phần "Ghi nhanh"
**Then** heading "Ghi nhanh" giữ nguyên; dưới nó là **một hàng ba ô `quick-entry-tile` rộng bằng nhau** (chia 1 : 1 : 1, cách nhau `space-sm`) theo thứ tự Chi · Thu · Chuyển; mỗi ô: viền 1px `outline-variant`, bo `rounded.lg`, không nền, cao tối thiểu 88, padding `space-sm-md space-xs`; vòng tròn 44 ở trên, nhãn `label-lg` ở dưới, căn giữa; glyph Symbols Rounded 24, weight 400, fill 0 (UX-DR450)
**And** ô **Chi**: glyph `remove` màu `surface-container-lowest` trên vòng **đặc** `expense`; cả ô phủ `expense` 8% (tối 12%) và viền `expense` độ mờ 0.40; nhãn "Chi" `expense-text`. Ô **Thu**: glyph `add` `income-text` trên vòng `income` 12% (tối 16%), nhãn `on-surface`. Ô **Chuyển**: glyph `sync_alt` `primary` trên vòng `primary` 12% (tối 16%), nhãn `on-surface` (UX-DR450)
**And** ba nút của phương án B (Story 4.11: "+ Ghi khoản chi" nút chính, "+ Thu", "⇄ Chuyển khoản" nút phụ) không còn ở Home; key `quick-record-expense`, `quick-record-income`, `quick-record-transfer` chuyển sang ba ô để test cũ và integration test vẫn tìm được; `quick-record-button` và `RecordButtonTokens` vẫn giữ cho widget S38 (Story 12.4), story này không đổi widget, `sidebar-record-button` hay `book-header-actions`

**Given** bản web expanded (≥ 840), cột trái của Home (UX-DR435)
**When** hiển thị "Ghi nhanh"
**Then** vẫn là ba ô bằng nhau một hàng, tổng rộng tối đa 640, căn đầu; trong mỗi ô icon nằm bên trái nhãn (padding `space-sm-md space-md`, cao tối thiểu 64); nhãn đầy đủ "Ghi khoản chi", "Thu", "Chuyển khoản"; màu như compact (UX-DR450)

**Given** bề rộng nội dung từ 320 đến 1600 và cỡ chữ 100%, 130%, 200%
**When** đặt ba ô
**Then** ba ô luôn ở một hàng và rộng bằng nhau, không bao giờ xuống hai hàng; nhãn xuống dòng trong ô, không cắt, không tràn; ô cao theo chữ và ba ô cùng cao; vùng chạm mỗi ô ≥ 48 × 48; `layout_stress_test` có ca 320 × 100% và 320 × 200% cho compact, và 840 × 200% cho expanded (UX-DR450, NFR-11)

**Given** bàn phím hoặc trình đọc màn hình
**When** tiêu điểm tới một ô
**Then** mỗi ô là một nút (vai trò nút), không có trạng thái "đang chọn"; nhãn đọc giữ chuỗi ARB của Story 4.11: "Ghi khoản chi", "Ghi khoản thu", "Ghi Chuyển khoản" (en "Add expense", "Add income", "Add transfer"); tiêu điểm chỉ hiện `focus-ring`, nền không đổi; hover/nhấn là lớp trạng thái Material 3 theo màu nhãn; nhãn hiện mới qua ARB `vi`, `en`: compact "Chi", "Thu", "Chuyển" (en "Expense", "Income", "Transfer" `[ASSUMPTION]`), expanded "Ghi khoản chi", "Thu", "Chuyển khoản" (en "Add expense", "Income", "Transfer") (UX-DR450, UX-DR194)

**Given** chạm hoặc nhấn Enter/Space trên một ô
**When** form mở rồi đóng
**Then** mở S11 đúng tab như hiện nay (expanded: hộp thoại `record-form-panel`); sau Lưu hoặc khi đóng không lưu, tiêu điểm về đúng ô đã mở (UX-DR315)

**Given** Người xem, hoặc Người ghi tạm khoá
**When** xem Home
**Then** không có phần "Ghi nhanh" (cả heading), như hiện nay; Vai trò đổi khi đang mở thì phần này xuất hiện hoặc biến mất ngay, cùng điều kiện "được ghi" với [+] (FR-5)

**Given** chế độ sáng và tối, 5 chủ đề miễn phí (deepBlue, bigStone, money, indigoM3, sakura)
**When** chạy test tương phản cho ô Ghi nhanh
**Then** đạt và có test: glyph Chi / vòng `expense` ≥ 3:1 (deepBlue đo 10/12/2026: 3.58 sáng, 7.02 tối); glyph Thu / vòng ≥ 3:1 (4.79 / 7.50); glyph Chuyển / vòng ≥ 3:1 (5.30 / 6.45); nhãn "Chi" `expense-text` trên nền ô đã phủ màu ≥ 4.5:1; nhãn Thu, Chuyển `on-surface` trên nền màn ≥ 4.5:1; khi Story 13.1 (màu Thu/Chi tự chọn) đã có, test chạy cả với mọi cặp màu cho chọn; không mã hex viết thẳng (`color_literal_scan_test` vẫn qua) (DESIGN `quick-entry-tile`)

**Given** chế độ tối, khối `day-group` ở Sổ › Ngày (cả danh sách ngày dưới Lịch và kết quả tìm/lọc), S26, S27 và Home › "Giao dịch gần đây"
**When** dựng khối
**Then** nền khối là `surface-container` (không còn `surface-container-lowest`, vốn tối hơn nền màn `surface` ở mọi chủ đề `flex_color_scheme`: deepBlue `#0E1117` trên `#13161C`); tỷ lệ độ chói khối / nền màn ≥ 1.12 ở cả 5 chủ đề miễn phí, có test (deepBlue 1.15, sakura 1.13); hàng đang chọn (`selectedBackgroundDark`) và hover/nhấn của tiêu đề ngày (`hoverBackgroundDark`, `pressedBackgroundDark`) dùng `surface-container-high`; đường kẻ giữa hàng vẫn `outline-variant`; chế độ sáng không đổi (UX-DR451)
**And** các thẻ khác (Period card, `account-card`, `template-chip`, `summary-strip`, bảng S14) không đổi trong story này `[ASSUMPTION — DESIGN O-12]`

**Given** chữ trong khối ngày ở cả hai chế độ
**When** dựng hàng và tiêu đề ngày
**Then** tên Danh mục `label-lg` `on-surface` (600, không dưới 500), số tiền `currency-body` 600, ghi chú và dòng meta "Tài khoản tiền • Người tạo • giờ" `on-surface-variant` đầy đủ (không `withValues(alpha:)`, không màu mờ hơn), số ngày `on-surface`, tháng.năm `on-surface-variant`; `contrast_test` có thêm cặp tối trên `surface-container` cho 5 chủ đề miễn phí: `on-surface` (deepBlue 12.27), `on-surface-variant` (9.28), `income-text-dark` (10.37), `expense-text-dark` (8.36), chip thứ của tiêu đề ngày, mọi cặp chữ ≥ 4.5:1 (UX-DR451, DESIGN Colors › Bề mặt thẻ ở chế độ tối)
**And** tiêu đề ngày tách khỏi các hàng nhờ khối sáng hơn nền và chữ đầy đủ; không thêm đường kẻ dưới tiêu đề (`headerDivider` vẫn `none`) `[ASSUMPTION]`

**Given** test thiết kế đọc frontmatter DESIGN.md (`test/support/design_md.dart`)
**When** chạy
**Then** có test mới so hằng số mới (ví dụ `QuickEntryTileTokens`) với `quick-entry-tile`, và so `day-group.backgroundDark`, `day-group.pageSeparationMinDark`, `transaction-row.selectedBackgroundDark`, `day-group-header.hoverBackgroundDark` / `pressedBackgroundDark` với code; các test hiện có **không** phải sửa giá trị: `design_tokens_test.dart` (42 + 42 màu; nhóm `category-colors` nằm ngoài `colors`), `contrast_test.dart` (bảng chính 30 / 29 hàng; cặp mới nằm trong test riêng hoặc nhóm mới), `home_design_md_test.dart` (khối `quick-record-button` còn cho widget), `day_group_design_md_test.dart`; cập nhật `home_body_test.dart`, `template_row_test.dart`, `record_form_screen_test.dart`, `record_transfer_test.dart` ở chỗ tìm nút theo chữ "+ Ghi khoản chi" / "+ Thu" / "⇄ Chuyển khoản" hay theo `RecordButton`; unit test cho bộ chọn nền khối theo độ sáng

**Given** golden test
**When** chạy
**Then** golden Windows chụp lại trong story, golden Linux ở bước QA của epic: `home_templates_compact`, `home_offline_compact`, `home_expanded`, `shell_compact`, `shell_expanded`, `book_day_compact_dark`, `account_detail_compact`, `theme_dark_100`, `theme_dark_200`; thêm `home_quick_entry_compact_light`, `home_quick_entry_compact_dark`, `home_quick_entry_compact_200` và `book_day_compact_dark_sakura`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng Home và Sổ
**Then** có bước: Home compact thấy ba ô "Chi", "Thu", "Chuyển" trong một hàng (key `quick-record-*`); chạm "Chi" → S11 tab Chi → đóng → tiêu điểm về ô; chạm "Chuyển" → S11 tab Chuyển khoản → đóng; Cài đặt › Hiển thị đổi sang Tối → Home và Sổ › Ngày; `takeScreenshot` ở Home sáng (Ghi nhanh), Home tối và Sổ › Ngày tối; các bước cũ của Story 4.11 tìm nút theo key vẫn chạy

### Story 4.21: Màu icon Danh mục theo họ màu và cài đặt kiểu màu

As a Thành viên của Hộ,
I want icon Danh mục có màu dịu theo nhóm (ăn uống cam, đi lại xanh trời, lương xanh lá…) và chọn được kiểu màu trong Cài đặt,
So that tôi nhận ra Danh mục trong Sổ chỉ bằng một cái liếc như emoji của Money Manager, mà vẫn đổi được sang kiểu tôi thích.

*Nguồn: Sprint Change Proposal 10/12/2026 (Vuong chốt 10/12/2026). Làm sau Story 4.20 (dùng nền khối tối mới để đo tương phản). Money Manager parity: không áp dụng — Money Manager dùng emoji cho từng Danh mục; đây là cách vẽ riêng của OurMoney, không thêm trường màu cho Danh mục.*

**Acceptance Criteria:**

**Given** catalog icon Danh mục (`lib/presentation/categories/category_icons.dart`)
**When** build
**Then** mỗi khoá có đúng một họ màu `CategoryIconFamily` (amber, sand, teal, sky, indigo, violet, pink, green, slate) trong một map hằng (tree-shake được như catalog); mặc định theo nhóm của picker: Ăn uống → amber, Mua sắm và Gia đình → sand, Nhà cửa → teal, Đi lại → sky, Giáo dục → indigo, Giải trí → violet, Sức khoẻ → pink, Thu nhập → green, Khác → slate; ngoại lệ theo icon: `baby` → indigo, `receipt` → teal, `sparkle` và `scissors` → pink `[ASSUMPTION]` (UX-DR452)
**And** unit test: mọi khoá có họ; chỉ khoá của nhóm Thu nhập thuộc green; số họ là 9; một khoá mới chưa gán họ làm test hỏng

**Given** nhóm token `category-colors` ở frontmatter DESIGN.md
**When** dựng màu
**Then** chín họ sáng và chín họ `-dark` lấy đúng mã hex của frontmatter (không suy ra màu tối trong code); có test so hằng số với frontmatter (đọc nhóm `category-colors`, không đọc `colors`); độ sáng OKLCH của chín họ chênh nhau không quá 0.06 trong mỗi chế độ `[ASSUMPTION]` (đo 10/12/2026: 0.49–0.54 sáng, 0.76–0.81 tối) (UX-DR452)

**Given** kiểu **Theo danh mục** (mặc định)
**When** vẽ `CategoryIcon` của một Danh mục có icon
**Then** glyph màu họ của icon (`-dark` ở chế độ tối), vòng là cùng màu phủ 12% (sáng) / 16% (tối) trên nền thẻ, lớp phụ duotone cùng màu độ mờ 0.20 (thay `primary` 0.20); không bao giờ vòng đặc bão hoà (UX-DR452, UX-DR453)
**And** Danh mục không có icon hoặc có khoá app không biết: chữ cái đầu `label-lg` màu slate trên vòng slate; Chuyển khoản: `swap_horiz` (Symbols Rounded weight 400) màu slate trên vòng slate; Danh mục Chi có icon họ green: vẽ slate (xanh lá chỉ cho Thu) (UX-DR453)
**And** Danh mục không lưu màu: không thêm trường trên `households/{hid}/categories/{id}`, không migration; Danh mục cũ có màu ngay khi mở bản app mới; Rules của Danh mục không đổi (UX-DR453)

**Given** kiểu **Theo loại giao dịch**
**When** vẽ icon
**Then** Danh mục Chi: glyph `expense-text` trên vòng `expense` 12/16%; Danh mục Thu: glyph `income-text` trên vòng `income` 12/16%; Chuyển khoản: glyph và vòng `primary` (theo chủ đề); theo cặp màu Thu/Chi Người dùng chọn khi Story 13.1 đã có; `CategoryIcon` nhận loại (Chi, Thu, Chuyển khoản) từ nơi gọi; chỗ không biết loại (bộ chọn icon S30) vẽ theo loại của Danh mục đang sửa (UX-DR453)

**Given** kiểu **Đơn sắc**
**When** vẽ icon
**Then** vòng đặc `surface-container-highest`, glyph, chữ cái đầu và glyph Chuyển khoản `on-surface`, lớp phụ duotone `on-surface` 0.20 (UX-DR453)

**Given** mọi chỗ đang vẽ icon Danh mục: `transaction_row.dart` (Sổ, Home › Giao dịch gần đây, S26, S27, kết quả tìm/lọc), `record_pickers.dart` (picker Danh mục ở S11, Bộ lọc, Danh mục phí), `category_form_screen.dart` và `category_icon_picker.dart` (S30), `category_breakdown_list.dart` (danh sách "Chi tiết theo Danh mục" và chú giải của Báo cáo), Ngân sách, `trash_screen.dart`
**When** Người dùng đổi kiểu
**Then** mọi chỗ đổi ngay theo kiểu đang chọn; ô trong bộ chọn icon S30 ở kiểu Theo danh mục mang màu họ của chính icon đó (Người dùng thấy trước màu); biểu đồ (thanh xếp chồng, chấm chú giải, xu hướng) **giữ** `chart-*` như cũ `[ASSUMPTION — UX-Q28, DESIGN O-11, Vuong chưa quyết]` (UX-DR455)
**And** trình đọc màn hình vẫn bỏ qua icon (tên Danh mục luôn đứng cạnh); không màn nào đặt màu icon Danh mục riêng ngoài `CategoryIcon`

**Given** Cài đặt › Hiển thị (S34), mọi Vai trò, Android và web
**When** mở Cài đặt
**Then** có `settings-row` "Màu icon danh mục" (en "Category icon colours") ngay sau "Chủ đề màu", dòng dưới là kiểu hiện tại; chạm mở sheet chọn một (expanded: hộp thoại) ba hàng radio: "Theo danh mục" + nhãn "Mặc định" + mô tả "Mỗi danh mục một màu theo icon"; "Theo loại giao dịch" + "Màu theo Chi, Thu và Chuyển khoản"; "Đơn sắc" + "Không màu, tương phản cao"; mỗi hàng có hàng xem trước năm icon thật (Ăn uống, Đi lại, Giải trí, Lương, Chuyển khoản) vẽ bằng `CategoryIcon` ở kiểu đó; chuỗi qua ARB `vi`, `en` (UX-DR454, FR-25, FR-43)
**And** chọn một kiểu thì sheet đóng, app đổi ngay mọi màn, không tải lại; tiêu điểm về hàng; trình đọc màn hình đọc "Màu icon danh mục, Theo danh mục, nút", hàng xem trước là trang trí (UX-DR454, UX-DR441)

**Given** Người dùng chọn một kiểu
**When** lưu
**Then** ghi `users/{uid}.category_icon_style` = `by_category` | `by_kind` | `mono` bằng một lần ghi một trường có merge, offline-first, không Command, như `theme_scheme` (Story 1.11); thiết bị khác của Người dùng đổi theo khi đồng bộ; không đổi màn của Thành viên khác (AD-3, FR-25)
**And** chưa có trường → `by_category`; giá trị app không biết (bản app khác) → hiện `by_category` nhưng **không** ghi đè hay xoá giá trị đã lưu, cho tới khi Người dùng tự chọn lại; có unit test cho phần đọc giá trị

**Given** `firestore.rules`, `match /users/{uid}`
**When** sửa Rules
**Then** `category_icon_style` vào `settingKeys()`; `validValue` chỉ nhận chuỗi `by_category`, `by_kind` hoặc `mono` `[ASSUMPTION]` (chỉ ba giá trị; khác `theme_scheme`, vốn nhận chuỗi 1–32 ký tự); create dùng `absentOrValid`, update dùng `unchangedOrValid` (không xoá được trường); chú thích đầu khối nêu trường mới (AD-3, AD-6)
**And** `test/rules/firestore.test.ts` có `describe('category_icon_style (Story 4.21)')`: chủ sở hữu tạo được và đổi qua lại ba giá trị (set merge và update); từ chối chuỗi khác (`'x'`, `'BY_KIND'`, `''`), `null`, số, boolean, mảng ở cả create lẫn update; từ chối xoá trường; người dùng khác không đọc, không ghi được; sau khi có `deleted_at` mọi lần ghi bị từ chối; các test `theme_scheme` và trường cũ vẫn qua

**Given** test tương phản của bảng màu
**When** chạy (`test/presentation/theme/category_icon_contrast_test.dart` hoặc tên tương tự)
**Then** với 9 họ × 3 kiểu × 5 chủ đề miễn phí × sáng/tối, trên mọi nền có icon (nền khối `day-group`: sáng `surface-container-lowest`, tối `surface-container`; nền sheet `surface-container-lowest`; nền màn `surface`): glyph / (vòng đã phủ trên nền) ≥ 3:1; ghi tỷ lệ thấp nhất đo được vào spec; nếu có cặp dưới 3:1 thì chỉnh mã hex trong `category-colors` (giữ cùng họ, cùng độ sáng), ghi tỷ lệ mới vào DESIGN › Colors › Màu icon Danh mục và nêu trong PR (đo 10/12/2026 không có cặp nào dưới ngưỡng: thấp nhất 4.32 sáng amber, 5.32 tối indigo); không mã hex viết thẳng trong `lib/` ngoài file token

**Given** test thiết kế đọc frontmatter DESIGN.md
**When** chạy
**Then** có test so hằng số của `category-icon` (glyphSize 22, fillOpacity 0.12, fillOpacityDark 0.16, duotoneLayerOpacity 0.20, kiểu đơn sắc, `noIconFamily`, `transferFamily`, `expenseOnGreen`) với code; trong cùng story xoá hai khoá cũ `transaction-row.leadingIconBackground` và `leadingIconColor` khỏi DESIGN.md và dòng `expect(row['leadingIconBackground'], '{colors.surface-container-high}')` trong `day_group_design_md_test.dart` (thay bằng `leadingIcon: '{components.category-icon}'`); `design_tokens_test.dart` và bảng chính của `contrast_test.dart` không đổi; cập nhật `category_icon_picker_test.dart`, `categories_screen_test.dart`, `category_form_screen_test.dart`, `transaction_row_test.dart`, `delete_category_test.dart`, test của `record_pickers` và `settings_screen` ở chỗ kiểm màu cũ

**Given** golden test
**When** chạy
**Then** golden Windows chụp lại trong story, golden Linux ở bước QA của epic: `book_day_compact`, `book_day_compact_dark`, `book_day_compact_200`, `book_day_compact_dark_sakura`, `home_templates_compact`, `home_expanded`, `home_quick_entry_compact_dark`, `account_detail_compact`, `categories_compact`, `category_picker_compact`, `record_category_picker`, `reports_category_compact`, `reports_category_compact_dark`, `settings_compact`, `delete_category_*`; thêm `category_icon_styles_light` và `category_icon_styles_dark` (lưới 9 họ × 3 kiểu, cả chữ cái đầu và Chuyển khoản) và `settings_category_icon_sheet`

**Given** `integration_test/app_test.dart` trên Firebase Emulator
**When** chạy luồng Cài đặt và Sổ
**Then** có bước: Sổ › Ngày có Giao dịch Ăn uống, Lương và một Chuyển khoản → icon theo họ màu; ⚙ › Cài đặt › Hiển thị › "Màu icon danh mục" → sheet có ba lựa chọn, "Theo danh mục" đang chọn → chọn "Đơn sắc" → về Sổ, icon đơn sắc; đọc `users/{uid}` trên Emulator thấy `category_icon_style: 'mono'`; chọn lại "Theo danh mục"; `takeScreenshot` ở Sổ theo danh mục (sáng), sheet chọn kiểu, Sổ đơn sắc và Sổ theo danh mục ở chế độ tối

## Epic 5: Quyền với dữ liệu và sẵn sàng lên Google Play

Mọi Thành viên xuất được dữ liệu mình được xem; Chủ hộ xoá được cả Hộ; Người dùng tự xoá tài khoản trong app hoặc qua link web công khai; rút lại đồng ý đi cùng luồng xoá; có trang chính sách bảo mật tối thiểu. Xong epic này mới bật job đẩy lên kênh thử nghiệm Google Play. Phần xuất và xoá cho vùng Quỹ riêng được mở rộng ở Epic 6.

**FRs:** FR-31 (sổ chung) · **CR:** CR-1 (rút lại), CR-2 (bản tối thiểu), CR-3, CR-10 · **Quyết định:** D-2, D-3, D-4 · **Kiến trúc:** AD-5 (`deleteHousehold`, `deleteAccount`), AD-6, AD-15, AD-16, AD-18, AD-20, AD-24, Deferred (câu hỏi pháp lý chốt trước phát hành P1) · **UX-DR:** UX-DR147, UX-DR158, UX-DR176, UX-DR268, UX-DR270, UX-DR347, UX-DR352, UX-DR380, UX-DR381
**UX-DR bổ sung (rà độ phủ):** UX-DR132 (F), UX-DR136 (J)

### Story 5.1: Xuất Excel và CSV

As a Thành viên (kể cả Người xem),
I want xuất sổ mình được xem ra Excel hoặc CSV cho một Kỳ, toàn bộ hoặc một khoảng tuỳ chọn,
So that tôi lưu trữ, đối chiếu hoặc mang dữ liệu đi nơi khác.

**Acceptance Criteria:**

**Given** nút Xuất ở Báo cáo, menu ⋮ của Sổ hoặc Cài đặt
**When** mở S19 (bottom-sheet "Xuất")
**Then** chọn định dạng Excel (.xlsx) hoặc CSV và khoảng Kỳ đang xem (mặc định) / Toàn bộ dữ liệu / Tuỳ chọn; nút chính nói rõ việc, ví dụ "Xuất CSV · 05/11 – 04/12/2026"; xong thì lưu về máy hoặc mở bảng chia sẻ (FR-31, UX-DR158, UX-DR352)

**Given** file xuất
**When** tạo
**Then** tên cột theo Ngôn ngữ giao diện; chứa Giao dịch (kể cả Chuyển khoản, phí, số âm, điều chỉnh), Tài khoản tiền và cài đặt của chúng (loại kể cả Quỹ, nhóm, Tính vào tổng), Danh mục; bộ cột Excel này là bộ cột chuẩn mà file mẫu nhập ở Epic 9 dùng lại (FR-31, FR-43, FR-57)
**And** chỉ chứa dữ liệu người xuất được xem; Chuyển khoản vào/ra Quỹ riêng của người khác ghi "Quỹ riêng", không kèm tên (FR-13, D-3)
**And** các epic sau thêm dữ liệu của chúng vào file xuất (Trả góp, cài đặt thẻ ở Epic 7; Ghi chú theo ngày ở Epic 11)

**Given** đang tạo file
**When** chờ hoặc lỗi
**Then** "Đang tạo file…" (tiến độ không xác định); lỗi "Không tạo được file" + "Thử lại"; xuất từ dữ liệu trên máy nên chạy được cả khi offline [ASSUMPTION] (UX-DR268)

**Given** danh sách "Không đồng bộ được" hoặc outbox của Hộ vừa rời (Epic 3)
**When** người dùng xem lại
**Then** có thêm lựa chọn "Xuất ra file" bên cạnh "Bỏ" (AD-20, UX-DR270)

### Story 5.2: Xuất JSON đầy đủ

As a Thành viên,
I want xuất toàn bộ dữ liệu mình được xem ra JSON có phiên bản định dạng,
So that sau này khôi phục được dù đổi ngôn ngữ hay đổi app.

**Acceptance Criteria:**

**Given** Cài đặt › Xuất
**When** chọn JSON (chỉ có ở Cài đặt)
**Then** file dùng tên trường kỹ thuật cố định, không theo ngôn ngữ, kèm phiên bản định dạng; chứa mọi entity người xuất được xem với ID gốc (FR-31, UX-DR352)
**And** cùng quy tắc riêng tư Quỹ riêng như Story 5.1 (D-3)

**Given** một file JSON vừa xuất
**When** chạy test đọc lại
**Then** đọc lại được đủ entity và đúng số dư, làm nền cho khôi phục ở P2 (FR-49)

### Story 5.3: Xoá Hộ

As a Chủ hộ,
I want xoá hẳn một Hộ (ví dụ Hộ thử của mốc tầng 2),
So that dữ liệu không dùng nữa không còn nằm trên máy chủ.

**Acceptance Criteria:**

**Given** Chủ hộ ở cuối S21
**When** chọn "Xoá Hộ"
**Then** luồng hai bước nêu số Thành viên và dữ liệu sẽ bị xoá; bước cuối yêu cầu đăng nhập lại nếu lần đăng nhập đã quá 5 phút (FR-31, UX-DR380)

**Given** xác nhận
**When** Command `deleteHousehold` chạy
**Then** trước hết ghi xác ghi `households/{hid}.deleted_at` + `server_updated_at` để máy khác thấy, rồi xoá cứng mọi dữ liệu Hộ (kể cả mọi vùng `private/*`) như một job tiếp tục được nếu bị gián đoạn; document job chỉ máy chủ ghi; ghi `audit_log` (AD-5, AD-6)
**And** dữ liệu đã xoá rời khỏi bản sao lưu trong ≤ 14 ngày (AD-16, D-4)

**Given** Hộ chỉ còn một Thành viên
**When** người đó mở cuối S21
**Then** "Rời Hộ" có trở lại và dẫn vào đúng luồng xoá Hộ hai bước (FR-6, UX-DR380)

**Given** Thành viên khác đang mở Hộ bị xoá
**When** đồng bộ tới
**Then** hiện "Hộ <tên> đã bị xoá"; còn thay đổi chưa đồng bộ thì nêu số và cho "Xuất ra file" hoặc "Bỏ"; sau xác nhận dữ liệu Hộ bị dọn khỏi máy (UX-DR270, AD-15)

### Story 5.4: Xoá tài khoản trong app và rút lại đồng ý

As a Người dùng,
I want tự xoá tài khoản và dữ liệu của mình trong app, không phải liên hệ ai,
So that tôi thực hiện được quyền của mình với dữ liệu cá nhân.

**Acceptance Criteria:**

**Given** Home
**When** đi Hộ › Cài đặt › Xoá tài khoản (≤ 3 chạm; desktop ở Settings)
**Then** bước 1 nêu dữ liệu bị xoá, dữ liệu giữ lại và thời hạn (bản sao lưu ≤ 14 ngày), Hộ nào sẽ bị xoá; với mỗi Hộ mình là Chủ hộ và còn người khác thì chọn Chủ hộ mới — bỏ qua thì quyền chuyển cho Người ghi vào Hộ sớm nhất, không có Người ghi thì cho Thành viên vào sớm nhất; bước 2 xác nhận lần cuối (FR-31, UX-DR176, UX-DR381, D-4)
**And** còn thay đổi chưa đồng bộ thì cảnh báo như S36

**Given** xác nhận và đã đăng nhập trong 5 phút
**When** Command `deleteAccount` chạy
**Then** đặt xác ghi `users/{uid}.deleted_at` (Rules từ chối mọi lần ghi của `uid` này từ đó), thu hồi refresh token, đổi `display_name` thành "Thành viên cũ" ở mọi Hộ còn Thành viên khác, xoá các Hộ mà người đó là Thành viên duy nhất, xoá hẳn vùng riêng của mọi membership, xoá tài khoản đăng nhập; là job tiếp tục được (FR-31, AD-5)
**And** dữ liệu đang dùng xoá ngay; máy của người đó dọn cache và về S1 (AD-15, D-4)

**Given** Cài đặt › Giới thiệu & pháp lý › Rút lại đồng ý
**When** chọn rút lại đồng ý xử lý dữ liệu cốt lõi
**Then** đi vào đúng luồng xoá tài khoản hai bước; rút lại Analytics hoặc báo lỗi thì chỉ ghi một bản ghi đồng ý mới qua `recordConsent` và tắt thu thập tương ứng (CR-1, AD-24)

### Story 5.5: Trang xoá tài khoản công khai và chính sách bảo mật tối thiểu

As a người đã gỡ app,
I want vào một trang web để đăng nhập và xoá tài khoản OurMoney,
So that tôi xoá được dữ liệu mà không cần cài lại app.

**Acceptance Criteria:**

**Given** URL công khai trên Cloudflare Workers Static Assets (cùng tên miền với bản web)
**When** mở S8
**Then** một trang, không dùng khung điều hướng app: đăng nhập Google/email → cùng luồng hai bước như S37, gọi `deleteAccount` (FR-31, CR-10, UX-DR147)
**And** lỗi: sai đăng nhập; mất mạng ("Cần mạng" + Thử lại); tài khoản đã xoá ("Tài khoản này đã được xoá"); không có trạng thái "đang chờ xoá" vì dữ liệu đang dùng bị xoá ngay (D-4, thay câu chữ UX-DR347)

**Given** trang chính sách bảo mật tối thiểu bằng tiếng Việt
**When** đăng
**Then** đặt trên Cloudflare cạnh trang xoá tài khoản; nêu dữ liệu nhạy cảm được xử lý, mục đích, nơi lưu (`asia-southeast1`), dữ liệu giữ lại và thời hạn (bản sao lưu ≤ 14 ngày), cách xoá tài khoản và link S8; link chính sách ở S2 trỏ tới trang này (CR-2, D-2, D-4)
**And** thời hạn giữ bằng chứng đồng ý sau khi xoá tài khoản được chốt với người có chuyên môn pháp lý và ghi vào trang trước khi phát hành (Deferred, Q7)

### Story 5.6: Sẵn sàng phát hành lên kênh thử nghiệm Google Play

As a chủ sản phẩm,
I want một danh sách kiểm tra phát hành và job CI đẩy app lên kênh thử nghiệm Google Play,
So that gia đình cài OurMoney qua Google Play mà app vẫn đúng yêu cầu của Google Play và luật dữ liệu cá nhân.

**Acceptance Criteria:**

**Given** Story 5.1–5.5 đã xong
**When** chạy danh sách kiểm tra phát hành
**Then** xác nhận: CR-1 (đồng ý + rút lại), CR-2 (trang chính sách tối thiểu), CR-3 (xuất), CR-10 (xoá trong app và qua link web) đều chạy được trên `prod`; link S8 và link chính sách đã khai trong mục An toàn dữ liệu của Google Play; tên miền trùng developer website (CR-10, AD-16)

**Given** quy trình khôi phục sao lưu (restore sang database mới rồi đối soát)
**When** tập dượt trên `dev`
**Then** khôi phục thành công và ghi lại các bước, trước lần phát hành đầu (AD-16, NFR-9)

**Given** CI
**When** bật job đẩy AAB
**Then** bản `prod` ký đúng, build `--obfuscate --split-debug-info`, lên kênh thử nghiệm Google Play; job chỉ chạy khi các bước kiểm tra ở trên đã đánh dấu xong (AD-16)

## Epic 6: Quỹ riêng

Mỗi Thành viên được ghi có Quỹ riêng mà người khác, kể cả Chủ hộ, không thấy; người khác chỉ chuyển tiền vào được. Lớp dữ liệu (vùng `private/{membership_id}`, bí danh `pf:`, `LedgerWriter` chọn vùng, Rules vùng riêng) đã có từ Epic 3; epic này làm giao diện, ghim Chuyển khoản đến, đổi vùng, rà kín mọi bề mặt, và mở rộng xuất/xoá (Epic 5) cho vùng riêng.

**FRs:** FR-13 (Quỹ riêng), FR-31 (vùng riêng) · **CR:** CR-3 (phần Quỹ riêng) · **Quyết định:** D-1, D-3 · **Kiến trúc:** AD-3, AD-4, AD-15, AD-20, AD-21, AD-22, AD-23 · **UX-DR:** UX-DR168, UX-DR193, UX-DR308, UX-DR324–UX-DR340, UX-DR374, UX-DR377, UX-DR387; component `private-fund-badge`

### Story 6.1: Tạo Quỹ riêng và Quỹ nhận mặc định

As a Chủ hộ hoặc Người ghi,
I want tạo Quỹ riêng chỉ mình thấy và chọn Quỹ nhận tiền người khác chuyển cho tôi,
So that tôi có khoản tiền riêng mà vẫn dùng chung một sổ với gia đình.

**Acceptance Criteria:**

**Given** S29 › "Tạo Quỹ"
**When** S25 mở với loại = Quỹ
**Then** Chủ hộ chọn Chung hoặc Riêng, Người ghi chỉ có Riêng; form có tên, tiền tệ, số dư ban đầu, nhóm (mặc định "Quỹ"), công tắc "Quỹ nhận mặc định" (bật sẵn nếu là Quỹ riêng đầu tiên) và dòng giải thích quyền riêng tư (FR-13, FR-5, UX-DR377)
**And** `LedgerWriter` ghi Quỹ vào `households/{hid}/private/{membership_id}/accounts`; `default_receiving_fund_id` ở `private/{membership_id}` (AD-3)

**Given** chủ Quỹ
**When** xem S29, S24, Home › Số dư, bộ chọn S11
**Then** thấy Quỹ riêng của mình như mọi Tài khoản tiền với `private-fund-badge` biến thể chủ Quỹ (tên Quỹ + khoá "Quỹ riêng"); Số dư vào tổng nhóm và tổng của chính mình (UX-DR193, UX-DR324)

**Given** một Thành viên khác, kể cả Chủ hộ
**When** xem S29, S24, Home, tổng Số dư
**Then** không có dòng nào của Quỹ riêng đó, tổng không gồm Số dư của nó, không lộ tên, Số dư hay số lượng Quỹ (FR-13, UX-DR331)
**And** test Rules chứng minh Chủ hộ đọc `private/{membership_id}` của người khác bị từ chối (AD-3, AD-6)

**Given** chủ Quỹ lưu trữ hoặc xoá Quỹ đang là Quỹ nhận mặc định
**When** còn Quỹ riêng khác
**Then** phải chọn Quỹ nhận mặc định mới trước khi xác nhận; Quỹ đang là mặc định không lưu trữ được; không còn Quỹ riêng nào thì Thành viên đó biến khỏi bộ chọn Đích của người khác [ASSUMPTION — UX-Q23] (UX-DR326, UX-DR328, AD-3)

### Story 6.2: Ghi sổ trong Quỹ riêng của mình

As a chủ Quỹ riêng,
I want ghi Thu, Chi trong Quỹ riêng và chuyển tiền giữa Quỹ riêng với các Tài khoản tiền khác,
So that Quỹ riêng có số dư đúng như mọi tài khoản.

**Acceptance Criteria:**

**Given** chủ Quỹ ghi Thu/Chi có Tài khoản tiền là Quỹ riêng của mình
**When** lưu
**Then** Giao dịch, Lịch sử sửa và khoản Chi phí (khi Nguồn là Quỹ riêng) nằm ở vùng `private/{membership_id}`; Thu/Chi ở sổ chung không bao giờ mang `pf:` (AD-3, AD-4)

**Given** chủ Quỹ chuyển tiền giữa Tài khoản tiền chung và Quỹ riêng của mình
**When** lưu
**Then** Chuyển khoản nằm ở sổ chung với phía Quỹ là bí danh `pf:{membership_id}`, và `transfer_sides/{txId}` ghi cùng batch ở vùng riêng; chuyển giữa hai Quỹ riêng của chính mình nằm hẳn trong vùng riêng (AD-3)
**And** chỉ người giữ membership tạo được Chuyển khoản ra khỏi `pf:{m}` (AD-3)

**Given** chủ Quỹ ở S26 của Quỹ riêng
**When** bấm "Điều chỉnh số dư"
**Then** chủ Quỹ tự điều chỉnh được; Giao dịch điều chỉnh nằm ở vùng riêng (D-1, FR-8)

**Given** Mẫu, gợi ý ghi chú có dùng Quỹ riêng
**When** lưu hoặc gợi ý
**Then** Mẫu dùng Quỹ riêng nằm ở vùng riêng, chỉ chủ Quỹ thấy; gợi ý ghi chú của người khác không lấy từ Giao dịch trong Quỹ riêng (FR-13, FR-16, UX-DR337)

### Story 6.3: Chuyển khoản vào Quỹ riêng của người khác

As a Thành viên được ghi,
I want chuyển tiền vào Quỹ riêng của vợ/chồng mà không thấy tên hay số dư quỹ đó,
So that tôi ghi được "chuyển cho Lan tiêu riêng" mà vẫn tôn trọng riêng tư của Lan.

**Acceptance Criteria:**

**Given** S11 tab Chuyển khoản
**When** mở bộ chọn Đích
**Then** có nhóm cuối "Quỹ riêng của Thành viên khác", mỗi Thành viên (đang `active`, có Quỹ riêng, `accepts_private_transfers = true`) một hàng "Quỹ riêng của Lan" kèm khoá và dòng phụ "Ẩn tên Quỹ và Số dư"; không có ở Nguồn hay ở Thu/Chi; mọi Quỹ riêng của cùng một người chung một nhãn (FR-13, UX-DR325, UX-DR332, UX-DR374)
**And** chọn rồi thì nút ⇄ tắt và đọc lý do (UX-DR313)

**Given** lưu Chuyển khoản tới "Quỹ riêng của Lan"
**When** ghi
**Then** Chuyển khoản ở sổ chung với Đích `pf:{membership_id của Lan}`; dòng hiện "Techcombank → Quỹ riêng của Lan" kèm `private-fund-badge`; Số dư Techcombank giảm như mọi Chuyển khoản (FR-13, UX-DR329)
**And** lưu lúc offline cũng được; Quỹ thật được xác định khi đồng bộ (UX-DR387)

**Given** máy của Lan đã có snapshot từ máy chủ cho cả sổ chung và vùng riêng
**When** use case `PinIncomingPrivateTransfers` chạy dưới khoá một-máy
**Then** nó ghi `transfer_side` ghim Chuyển khoản vào Quỹ nhận mặc định **tại lúc lưu**; đổi mặc định sau đó không chuyển khoản cũ; nếu tiền tệ Chuyển khoản khác tiền tệ Quỹ thì ghi `to_amount` và `to_fx_to_main`; Lan thấy khoản nhận với tên Quỹ thật (AD-3, AD-21, UX-DR327)
**And** chỉ Lan đổi Quỹ nhận của khoản đó được, bằng `repin` (AD-3)

**Given** S12 của Chuyển khoản chạm Quỹ riêng của Lan
**When** người khác xem
**Then** Người tạo của Chuyển khoản vào có Sửa và Xoá (Đích khoá ở "Quỹ riêng của Lan"); mọi người khác kể cả Chủ hộ chỉ xem, có dòng lý do "Giao dịch có Quỹ riêng của Lan — chỉ Lan hoặc người tạo sửa được"; Lan đủ hành động trên mọi Giao dịch của Quỹ mình (UX-DR335, AD-3)
**And** Lịch sử sửa ở mọi phiên bản ghi phía Quỹ là "Quỹ riêng của Lan" (FR-15, UX-DR334)

### Story 6.4: Kín trên mọi bề mặt và trong file xuất

As a chủ Quỹ riêng,
I want chắc chắn không chỗ nào trong app hay file xuất của người khác lộ Quỹ riêng của tôi,
So that riêng tư được thực thi thật chứ không chỉ ẩn giao diện.

**Acceptance Criteria:**

**Given** bộ test hai Người dùng (chủ Quỹ và Chủ hộ) trên cùng Hộ có Quỹ riêng với Thu, Chi, Chuyển khoản vào/ra
**When** Chủ hộ xem Sổ (mọi cách xem), S14, Home (Period card, Số dư, Giao dịch gần đây), S24, S26 phía bên kia, Báo cáo mọi tab, tìm kiếm và lọc, S12 và Lịch sử sửa, Mẫu, gợi ý ghi chú
**Then** Chủ hộ chỉ thấy Chuyển khoản vào/ra với nhãn "Quỹ riêng của <tên>"; không có dòng, nhãn che hay dòng gộp nào của Thu/Chi bên trong; mọi tổng không gồm chúng; không lọc được theo Quỹ riêng đó; chú thích "Không gồm Quỹ riêng của người khác" luôn hiện (FR-13, UX-DR329–UX-DR334)
**And** Chuyển khoản vào/ra Quỹ riêng vẫn tính vào Số dư Tài khoản tiền phía bên kia (UX-DR331)

**Given** chủ Quỹ xem cùng các bề mặt đó
**When** xem
**Then** Thu/Chi trong Quỹ riêng của mình vào Period card, tổng Sổ, Báo cáo của chính mình — báo cáo của hai người có thể khác nhau (FR-13, UX-DR324)

**Given** xuất Excel, CSV, JSON (Story 5.1, 5.2)
**When** chủ Quỹ xuất
**Then** file gồm toàn bộ dữ liệu Quỹ riêng của chính mình (CR-3)
**And** khi người khác xuất, Chuyển khoản vào/ra Quỹ riêng của chủ Quỹ ghi "Quỹ riêng", không kèm tên, và không có gì khác của Quỹ riêng đó (D-3, FR-31)

### Story 6.5: Đổi Giao dịch giữa sổ chung và Quỹ riêng

As a chủ Quỹ riêng,
I want sửa một Giao dịch từ tài khoản chung sang Quỹ riêng của mình (hoặc ngược lại),
So that tôi sửa được khi lỡ ghi nhầm chỗ.

**Acceptance Criteria:**

**Given** chủ Quỹ sửa Tài khoản tiền của một Thu/Chi từ tài khoản chung sang Quỹ riêng của mình
**When** lưu
**Then** `LedgerWriter` ghi bản ở vùng đích **giữ nguyên ID** (`create`, hoặc `move_in` đè lên xác ghi `moved` của chính ID đó); bản cũ thành xác ghi `move_out` đã xoá sạch (chỉ còn `id`, `moved: true`, `deleted_at`, trường bất biến và trường AD-12), không `restore` được (AD-22)
**And** khoản Chi phí đi kèm chuyển theo vùng đích; Lịch sử sửa cũ ở lại vùng cũ, lịch sử mới ở vùng mới (AD-22)

**Given** adapter đọc gặp cả bản còn sống và xác ghi `moved` cùng ID
**When** dựng `LedgerStore`
**Then** khử trùng theo ID và ưu tiên bản còn sống; máy người khác không còn thấy Giao dịch đã chuyển vào vùng riêng (AD-22, FR-13)

### Story 6.6: Quỹ riêng khi rời Hộ hoặc xoá tài khoản

As a Thành viên,
I want biết rõ Quỹ riêng của tôi bị xoá hẳn khi tôi rời Hộ hay xoá tài khoản,
So that không ai, kể cả Chủ hộ, đọc được nó sau khi tôi đi.

**Acceptance Criteria:**

**Given** Thành viên có Quỹ riêng với dữ liệu thật
**When** rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản (Command của Epic 2 và Epic 5)
**Then** vùng `private/{membership_id}` bị xoá hẳn; Chuyển khoản vào/ra ở sổ chung ở lại, vẫn tính vào Số dư phía bên kia, phía Quỹ hiện "Quỹ riêng của <tên>" (xoá tài khoản: "Quỹ riêng của Thành viên cũ"); không ai xem hay khôi phục được (FR-6, FR-31, AD-3, UX-DR325, UX-DR340)
**And** màn xác nhận rời Hộ và xoá tài khoản nhắc xuất file trước nếu muốn giữ (FR-6)

**Given** người đó vào lại Hộ bằng Lời mời mới
**When** có `membership_id` mới
**Then** Quỹ riêng cũ không quay lại; Quỹ cũ không còn trong bộ chọn Đích của người khác (AD-23, UX-DR340)

## Epic 7: Mọi loại Tài khoản tiền như Money Manager

Thẻ tín dụng có sao kê, Số phải trả và Trả góp; khoản vay, thấu chi, tiết kiệm, đầu tư, bảo hiểm, bất động sản, cho mượn/đi mượn và biểu đồ tài sản ròng; Chuyển khoản tính như Chi; đa tiền tệ kể cả Chuyển khoản khác tiền tệ. Trước khi làm, chủ sản phẩm kiểm tra trên máy đang dùng Money Manager cách tính số phải trả khi có Trả góp và cách hiện Chuyển khoản tính như Chi (điểm kiểm tra #1, #2, #5, #6).

**FRs:** FR-9, FR-10, FR-11, FR-50, FR-53 · **Quyết định:** D-5 · **UJ:** UJ-3 · **Kiến trúc:** AD-8 (`installment_plans`), AD-10, AD-11, AD-13 (quy tắc ngày 29–31) · **UX-DR:** UX-DR164, UX-DR166, UX-DR209, UX-DR222, UX-DR348–UX-DR350, UX-DR353, UX-DR354, UX-DR370, UX-DR372; component `net-worth-chart`, `collapsible-field`
**UX-DR bổ sung (rà độ phủ):** UX-DR129 (C), UX-DR139 (M), UX-DR264

### Story 7.1: Thẻ tín dụng và Dư nợ

As a Chủ hộ,
I want khai báo thẻ tín dụng với tài khoản thanh toán, ngày chốt sao kê, ngày thanh toán,
So that tôi luôn biết thẻ đang nợ bao nhiêu.

**Acceptance Criteria:**

**Given** S25 chọn loại thẻ tín dụng
**When** lưu
**Then** thẻ có Tài khoản tiền thanh toán, ngày chốt sao kê, ngày thanh toán; ngày 29–31 mà tháng không có thì dùng ngày cuối tháng (FR-9, UX-DR370)

**Given** khoản Chi bằng thẻ
**When** ghi
**Then** là Chi tại ngày chi (báo cáo theo ngày chi), Số dư thẻ âm; S27 hiện **Dư nợ** = tổng Chi chưa trả (= Số dư thẻ đổi dấu), không dấu, chữ trung tính, có dòng giải thích; S24 vẫn hiện Số dư thẻ là số âm (FR-9, UX-DR166, UX-DR372)

**Given** S27
**When** mở
**Then** thứ tự Dư nợ → khối Thẻ chỉ đọc (sửa ở S25) → Giao dịch gần đây của thẻ; là màn con giữ bottom-nav tab cha (UX-DR372)
**And** file xuất (Epic 5) có thêm cài đặt thẻ (FR-31)

### Story 7.2: Số phải trả và nút Trả thẻ

As a Chủ hộ,
I want thấy số phải trả của chu kỳ sao kê đã chốt và trả bằng một chạm,
So that tôi trả thẻ đúng hạn và dư nợ khớp sao kê ngân hàng.

**Acceptance Criteria:**

**Given** thẻ có chu kỳ sao kê đã chốt gần nhất
**When** tính
**Then** **Số phải trả** = Chi trong chu kỳ đó − phần đã trả, kèm giải thích (chu kỳ, phần Chi, hạn trả), hiện ở S27 ngay dưới Dư nợ; giá trị luôn được tính, không lưu (FR-9, AD-11, UX-DR372)

**Given** S27
**When** bấm "Trả <Số phải trả> từ <Tài khoản thanh toán>"
**Then** S11 mở Chuyển khoản từ tài khoản thanh toán sang thẻ, số tiền điền sẵn, sửa được trước khi lưu; trả sớm, trả một phần, trả nhiều lần đều được; mỗi lần giảm Dư nợ và Số phải trả (FR-9, UX-DR372, UJ-3)

### Story 7.3: Trả góp khi ghi khoản Chi trên thẻ

As a Chủ hộ hoặc Người ghi,
I want ghi một khoản mua trả góp n tháng trên thẻ,
So that báo cáo tính đủ khoản Chi ngày mua mà số phải trả mỗi tháng chỉ gồm phần đến hạn.

**Acceptance Criteria:**

**Given** S11 tab Chi với Tài khoản tiền là thẻ tín dụng
**When** mở trường thu gọn "Trả góp" và nhập n tháng
**Then** hiện trước số tiền mỗi phần (= tổng / n, phần lẻ dồn vào phần đầu); tài khoản khác thẻ không có trường này (FR-53, UX-DR222, UX-DR348)

**Given** lưu
**When** ghi
**Then** một Giao dịch Chi đủ số tiền vào ngày mua và một `installment_plans` (`transaction_id`, `card_account_id`, `n`, `start_cycle`, số tiền mỗi phần) trong cùng batch; không sinh Giao dịch cho từng phần (FR-53, AD-8)

**Given** chu kỳ sao kê đã chốt
**When** tính Số phải trả
**Then** = Chi trong chu kỳ **không tính khoản có Trả góp** + phần Trả góp đến hạn trong chu kỳ − phần đã trả; mỗi khoản Chi chỉ vào số phải trả một lần (FR-9) [ASSUMPTION: kiểm tra trên máy đang dùng MM]
**And** test với ví dụ chuẩn: chốt ngày 20; 15/3 mua tủ lạnh 12.000.000đ trả góp 6 tháng + ăn tối 500.000đ → Chi tháng 3 = 12.500.000đ; Dư nợ 12.500.000đ; Số phải trả chu kỳ chốt 20/3 = 2.500.000đ; Trả góp đã trả 1/6, còn lại 10.000.000đ; trả 2.500.000đ → Dư nợ còn 10.000.000đ (FR-9)

**Given** S12 của khoản Chi có Trả góp và S27
**When** xem
**Then** S12 có khối Trả góp (đã trả x/n, còn lại, tổng); S27 có "Trả góp đang chạy" với mỗi khoản: tên, Danh mục · ngày mua · n phần × số tiền, "đã trả x/n · Còn lại X trên Y"; x/n tính theo chu kỳ sao kê đã chốt (FR-53, UX-DR348, UX-DR372)

### Story 7.4: Gắn, sửa và tất toán sớm Trả góp

As a Chủ hộ hoặc Người ghi,
I want gắn Trả góp cho khoản Chi đã ghi, sửa số tháng hoặc tất toán sớm,
So that Trả góp trong sổ khớp với hợp đồng thật với ngân hàng.

**Acceptance Criteria:**

**Given** S12 của một khoản Chi trên thẻ, hoặc S27 › "Gắn Trả góp" → chọn khoản Chi của thẻ
**When** nhập n
**Then** app tính sẵn "đã trả x/n" từ ngày mua và các chu kỳ sao kê đã chốt, kèm giải thích; không cho sửa x bằng tay (FR-53, UX-DR349, D-5)

**Given** S27 hoặc S12
**When** chọn "Sửa" (đổi n) hoặc "Tất toán sớm"
**Then** hộp thoại nói phần chưa đến hạn xử lý thế nào; khoản Chi gốc giữ nguyên; tất toán sớm dồn hết phần còn lại vào chu kỳ sao kê kế tiếp [ASSUMPTION]; Lịch sử sửa gắn vào `transaction_id` của khoản Chi gốc (FR-53, AD-8, UX-DR350)
**And** file xuất (Epic 5) có thêm Trả góp (FR-31)

### Story 7.5: Khoản vay, thấu chi, tiết kiệm, đầu tư, bảo hiểm, bất động sản

As a Chủ hộ,
I want tạo các loại tài khoản vay nợ và tài sản như Money Manager,
So that sổ phản ánh đủ những gì nhà tôi có và nợ.

**Acceptance Criteria:**

**Given** S25
**When** chọn loại khoản vay, thấu chi, tiết kiệm, đầu tư, bảo hiểm, bất động sản, cho mượn hoặc đi mượn
**Then** tạo được với các trường chung (tên, tiền tệ, số dư ban đầu, nhóm mặc định theo loại, Tính vào tổng, Ẩn) (FR-10, UX-DR370)

**Given** tài khoản thấu chi
**When** Số dư âm
**Then** được phép âm và tính là nợ [ASSUMPTION: hành xử như nhóm Overdrafts của MM — kiểm tra trên máy đang dùng MM] (FR-10)

**Given** bất động sản hoặc đầu tư
**When** Chủ hộ cập nhật giá trị
**Then** dùng "Điều chỉnh số dư" (FR-8); không theo dõi giá thị trường hay danh mục đầu tư (FR-10)

### Story 7.6: Tài sản ròng và biểu đồ xu hướng

As a Thành viên,
I want thấy tài sản ròng của nhà qua từng Kỳ,
So that tôi biết nhà mình đang giàu lên hay nợ thêm.

**Acceptance Criteria:**

**Given** S24
**When** mở
**Then** `net-worth-chart` ở đầu: một điểm mỗi Kỳ cho tài sản ròng, tổng tài sản, tổng nợ; dòng tóm tắt bằng chữ (giá trị hôm nay + chênh lệch so với Kỳ trước); không nhãn trục tung, giá trị ở chú giải và "Xem dạng bảng"; chú thích "Chỉ gồm Tài khoản tiền bật Tính vào tổng. Không gồm Quỹ riêng của người khác." (FR-10, UX-DR209)

**Given** tính tài sản ròng
**When** cộng
**Then** = tổng Số dư mọi Tài khoản tiền đang "Tính vào tổng"; khoản vay, đi mượn, thấu chi âm, dư nợ thẻ là số âm; Tiền tệ phụ quy đổi theo tỷ giá đã lưu từng Giao dịch; chỉ gồm Quỹ riêng của chính người xem; tính bằng hàm thuần, không lưu (FR-10, FR-13, AD-11)

### Story 7.7: Chuyển khoản tính như Chi

As a Chủ hộ,
I want đánh dấu tài khoản tiết kiệm, bảo hiểm, đầu tư, khoản vay để tiền chuyển vào đó tính là Chi,
So that tiền đóng bảo hiểm hằng tháng hiện trong tổng chi như trên Money Manager.

**Acceptance Criteria:**

**Given** S25 của tài khoản tiết kiệm, bảo hiểm, đầu tư hoặc khoản vay
**When** Chủ hộ bật/tắt "Chuyển khoản tính như Chi" (mặc định tắt)
**Then** hộp thoại "Áp cho cả Chuyển khoản cũ, báo cáo sẽ tính lại"; cài đặt nằm trên Tài khoản tiền, không ghi gì vào Giao dịch (FR-50, AD-11, UX-DR353)

**Given** cài đặt đang bật
**When** tính tổng Sổ, báo cáo, widget và Carry-over
**Then** mọi Chuyển khoản **vào** tài khoản đó tính là Chi; trong Sổ vẫn là dòng Chuyển khoản (không Danh mục, trung tính) + tag "Tính như Chi"; Báo cáo tab Danh mục có dòng riêng mang tên Tài khoản tiền đích; tab Tài khoản tiền/Quỹ tính cho tài khoản nguồn để tổng các dòng = tổng Chi; không vào Ngân sách theo Danh mục (FR-50, UX-DR353)
**And** Chuyển khoản **ra** (rút tiết kiệm, nhận tiền bảo hiểm) vẫn là Chuyển khoản, không tính là Thu [ASSUMPTION: kiểm tra trên máy đang dùng MM]; `summary-card` ghi "trừ Chuyển khoản tính như Chi" (UX-DR189)

### Story 7.8: Tiền tệ phụ và tỷ giá hiện hành

As a Chủ hộ,
I want thêm Tiền tệ phụ với tỷ giá và tạo Tài khoản tiền bằng tiền tệ đó,
So that tôi ghi được tài khoản đô la hay ví tiền khi đi du lịch.

**Acceptance Criteria:**

**Given** S23 › Tiền tệ phụ (Chủ hộ)
**When** thêm tiền tệ và tỷ giá hiện hành, hoặc "Cập nhật mọi tỷ giá"
**Then** tỷ giá lưu là chuỗi thập phân ở `currencies/{code}`; cập nhật bằng tay hoặc lấy gợi ý tự động — chỉ đổi khi Chủ hộ chủ động xác nhận; áp cho Giao dịch mới, không đổi Giao dịch cũ (FR-11, AD-10, UX-DR354)

**Given** Hộ đã có Giao dịch
**When** xem Tiền chính ở S23
**Then** Tiền chính chỉ đọc [ASSUMPTION] (FR-11)

**Given** S25
**When** tạo Tài khoản tiền bằng Tiền tệ phụ
**Then** số dư ban đầu quy đổi về Tiền chính theo tỷ giá hiện hành lúc tạo; số chữ số lẻ theo chuẩn tiền tệ (VND 0; USD, EUR 2) (FR-11)

### Story 7.9: Ghi bằng Tiền tệ phụ và Chuyển khoản khác tiền tệ

As a người ghi sổ,
I want ghi khoản chi bằng đô la và chuyển tiền giữa tài khoản VND với tài khoản USD,
So that số dư mỗi bên đúng theo tiền tệ của nó và tổng vẫn quy về đồng.

**Acceptance Criteria:**

**Given** S11 Thu/Chi với Tài khoản tiền bằng Tiền tệ phụ
**When** nhập số tiền
**Then** số tiền theo tiền tệ của tài khoản; trường "Tỷ giá" thu gọn điền sẵn tỷ giá hiện hành, sửa được cho riêng Giao dịch, dòng phụ "≈ X ₫"; Giao dịch lưu `fx_to_main`; không ghi Thu/Chi bằng tiền tệ khác tiền tệ của tài khoản [ASSUMPTION: kiểm tra trên máy đang dùng MM] (FR-11, UX-DR354)

**Given** Chuyển khoản giữa hai tài khoản khác tiền tệ
**When** nhập
**Then** có ba ô số tiền nguồn, tỷ giá, số tiền đích; sửa tỷ giá hoặc số tiền đích thì ô kia tự tính lại và hiện nhãn "đã tính lại" (không chỉ đổi màu); lưu `to_amount` và `to_fx_to_main`; tỷ giá nguồn→đích chỉ suy ra để hiển thị; phí theo tiền tệ nguồn (FR-11, FR-14, AD-10, UX-DR354)

**Given** mọi tổng (báo cáo, Sổ, tài sản ròng, Ngân sách)
**When** tính
**Then** quy đổi từng Giao dịch về Tiền chính theo tỷ giá đã lưu của chính nó, qua một hàm làm tròn half-even; dòng Giao dịch hiện tiền tệ gốc (FR-11, AD-10)

## Epic 8: Sổ tự chạy — Giao dịch định kỳ và Carry-over

Tiền học của Bin tự hiện mỗi Kỳ, bỏ qua được riêng một lần; số dư chuyển sang Kỳ sau đúng như Money Manager. Trước khi làm, chủ sản phẩm kiểm tra trên máy đang dùng Money Manager điểm #7 (định kỳ "đầu tháng") và #10 (Carry-over).

**FRs:** FR-17, FR-54 · **UJ:** UJ-5 (phần P1; nhắc trước ngày là FR-28, P2) · **Kiến trúc:** AD-3, AD-7, AD-11, AD-13, AD-21 · **UX-DR:** UX-DR171, UX-DR206, UX-DR337, UX-DR358, UX-DR359, UX-DR361, UX-DR386; component `carry-over-row`
**UX-DR bổ sung (rà độ phủ):** UX-DR405, UX-DR406

### Story 8.1: Tạo và quản lý Giao dịch định kỳ

As a Chủ hộ hoặc Người ghi,
I want tạo Giao dịch Thu, Chi hoặc Chuyển khoản lặp mỗi N ngày, tuần, tháng hoặc năm,
So that những khoản cố định như học phí, tiền điện không phải ghi tay mỗi lần.

**Acceptance Criteria:**

**Given** Hộ › Giao dịch định kỳ (S32; desktop: Settings › Recurring)
**When** tạo một quy tắc
**Then** form như S11 (Thu, Chi hoặc Chuyển khoản) cộng chu kỳ "mỗi N ngày/tuần/tháng/năm", ngày bắt đầu, và cách hiện lần lặp: **vào đúng ngày** hoặc **từ ngày đầu Kỳ** chứa ngày đó (FR-17, UX-DR171)
**And** `recurring_rules` có `effective_from` và `version`; Chủ hộ và Người ghi tạo được, Người xem không; có test Rules (AD-13, FR-5)

**Given** quy tắc dùng Quỹ riêng của chính người tạo
**When** lưu
**Then** quy tắc nằm ở vùng riêng, chỉ chủ Quỹ thấy; người khác không chọn được "Quỹ riêng của <tên>" làm Đích của quy tắc [ASSUMPTION — UX-Q21] (FR-13, AD-3, UX-DR337)

**Given** S32 trống
**When** mở
**Then** một câu nói danh sách là gì + nút tạo theo Vai trò (UX-DR265)

### Story 8.2: Tự sinh lần lặp đúng một lần

As a Thành viên,
I want lần lặp tự xuất hiện trong sổ đúng ngày mà không bao giờ bị trùng,
So that sổ đúng dù cả nhà mở app trên nhiều máy hay mất mạng lúc đến hạn.

**Acceptance Criteria:**

**Given** máy của Thành viên được ghi mở app lúc có mạng
**When** listener của quy tắc và sổ đã có snapshot từ máy chủ
**Then** tác vụ sinh chạy dưới khoá một-máy (Web Locks trên web), sinh tới hôm nay (chế độ "từ đầu Kỳ" thì tới cuối Kỳ hiện tại); mỗi lần lặp một batch qua `LedgerWriter`, ID UUID v5 `(rule_id, ngày lặp)`, `created_by = rule.created_by`, `generated_by` = người trên máy đã sinh; không dùng Cloud Function (FR-17, AD-13, AD-21)
**And** người dùng không thấy bước sinh (UX-DR386)

**Given** hai máy cùng sinh một lần lặp
**When** đồng bộ
**Then** chỉ một Giao dịch tồn tại (tạo trùng ID xác định được coi là thành công); có contract test với hai máy (FR-17, AD-12)

**Given** lần lặp đến hạn khi mọi máy mất mạng
**When** máy đầu tiên có mạng lại mở app
**Then** lần lặp được sinh với đúng ngày của nó (FR-17)
**And** lần lặp hằng tháng/hằng năm vào ngày 29–31 mà tháng không có thì rơi vào ngày cuối tháng (FR-17)

**Given** máy của Người xem, hoặc máy không có quyền tạo đúng Giao dịch đó (ví dụ nguồn là `pf:` của người khác)
**When** mở app
**Then** không sinh; Rules chỉ cho tạo lần lặp khi quy tắc còn sống, `occurred_on ≥ effective_from` và `rule_version` khớp (FR-17, AD-13)
**And** lần lặp hiện trước (chế độ "từ đầu Kỳ") tính vào Số dư và báo cáo theo ngày của nó [ASSUMPTION: kiểm tra trên máy đang dùng MM]

### Story 8.3: Lần lặp sắp tới, sửa hoặc bỏ qua một lần

As a Chủ hộ hoặc Người ghi,
I want xem các lần lặp sắp tới, sửa hoặc bỏ qua riêng một lần, hoặc đổi lịch từ nay về sau,
So that tháng trường cho nghỉ hè tôi bỏ qua học phí mà không phải sửa cả chuỗi.

**Acceptance Criteria:**

**Given** S32
**When** xem "Lần lặp sắp tới"
**Then** danh sách lần lặp của mọi quy tắc mình được xem, sắp theo ngày; là phép suy ra bằng hàm thuần, không lưu; không gồm quy tắc dính Quỹ riêng của người khác (FR-17, AD-13, FR-13)

**Given** một lần lặp sắp tới
**When** chọn "Bỏ qua lần này"
**Then** tạo trước xác ghi của lần lặp đó (cùng ID UUID v5, có `deleted_at`) nên máy nào cũng không sinh lại (FR-17, AD-13)
**And** test UJ-5: bỏ qua lần tháng 6 → báo cáo Kỳ tháng 6 không có học phí, Kỳ tháng 7 tự có lại

**Given** một lần lặp
**When** chọn "Sửa lần này"
**Then** chỉ Giao dịch của lần đó đổi; chuỗi giữ nguyên (FR-17)

**Given** sửa lịch của quy tắc
**When** lưu
**Then** `version` tăng, thay đổi chỉ áp từ `effective_from`; lần lặp đã sinh trước đó giữ nguyên (AD-13)

### Story 8.4: Chuyển số dư sang Kỳ sau (Carry-over)

As a Chủ hộ,
I want bật chuyển số Còn lại cuối Kỳ sang đầu Kỳ kế tiếp,
So that sổ của nhà tôi xem giống hệt cách tôi đã quen trên Money Manager.

**Acceptance Criteria:**

**Given** S23 công tắc "Chuyển số dư sang Kỳ sau" (Chủ hộ, mặc định tắt)
**When** bật hoặc tắt
**Then** hộp thoại nói các cách xem sổ sẽ tính lại; cài đặt nằm ở `settings`, không ghi gì vào Giao dịch (FR-54, AD-11, UX-DR361)

**Given** Carry-over đang bật
**When** xem Sổ › Ngày, Lịch, Tổng kết
**Then** đầu mỗi Kỳ có `carry-over-row` "Chuyển từ Kỳ trước" (không phải Giao dịch, không chạm được), đã gồm phần chuyển từ các Kỳ trước nữa; Còn lại của Kỳ mới tính cả phần này; chuỗi bắt đầu từ Kỳ đầu tiên có Giao dịch trong Hộ, kể cả khi bật sau (FR-54, UX-DR206, UX-DR358, UX-DR359) [ASSUMPTION: kiểm tra trên máy đang dùng MM]

**Given** Carry-over đang bật
**When** xem Báo cáo, Ngân sách, Sổ › Tuần/Tháng, "Tổng của kết quả", thẻ theo Tài khoản tiền ở S14, màn Tài khoản tiền
**Then** không có phần chuyển sang; màn Tài khoản tiền luôn hiện Số dư luỹ kế; Period card trên Home và widget tổng không gồm phần chuyển sang [ASSUMPTION — UX-Q18] (FR-54, UX-DR361)

**Given** tính Còn lại để chuyển sang
**When** cộng
**Then** theo quy tắc tổng FR-25 (gồm ngoại lệ Chuyển khoản tính như Chi) và theo quyền xem của từng người (FR-13); bằng hàm thuần, không lưu (FR-54, AD-11)

## Epic 9: Chuyển cả nhà từ Money Manager sang trong một buổi tối

Chủ hộ nhập file Excel theo mẫu, file xuất và file sao lưu `.mmbak` của Money Manager (Story 9.5, thêm 11/12/2026) vào **Hộ mới của gia đình** (Hộ thử của mốc tầng 2 xoá bằng Epic 5 — P6); nhập lại không trùng; hoàn tác được một lần nhập; xong thì có danh sách việc cần khai lại. File xuất thật của Money Manager đã có (06/12/2026, chỉ trên máy dev, không commit); định dạng ở `docs/money-manager-export-format.md`, bộ test dùng file giả `test/fixtures/money_manager/money_manager_export_sample.xlsx`. File sao lưu: định dạng ở `docs/money-manager-backup-format.md`, file giả `test/fixtures/money_manager/money_manager_backup_sample.mmbak` (sinh bằng `tool/fixtures/make_money_manager_backup.py`).

**FRs:** FR-30, FR-57 · **UJ:** UJ-1 · **Quyết định:** D-5 · **Kiến trúc:** AD-7, AD-8, AD-10, AD-12, AD-15, AD-20, AD-25, Deferred (chọn thư viện Excel; phiên bản `sqlite3` cho Story 9.5) · **UX-DR:** UX-DR174, UX-DR252, UX-DR267, UX-DR338, UX-DR351, UX-DR378
**UX-DR bổ sung (rà độ phủ):** UX-DR399, UX-DR400

### Story 9.1: Nhập hàng loạt từ file Excel theo mẫu

As a Chủ hộ,
I want tải file Excel mẫu, điền Giao dịch từ bất kỳ nguồn nào rồi nhập vào Hộ,
So that tôi đưa được dữ liệu cũ vào OurMoney mà không phải ghi tay từng dòng.

**Acceptance Criteria:**

**Given** Cài đặt › Nhập (S35; chỉ Chủ hộ thấy mục này [ASSUMPTION])
**When** chọn nguồn "Excel theo mẫu" và "Tải file mẫu"
**Then** nhận file `.xlsx` với tên cột theo Ngôn ngữ giao diện, đúng bộ cột của file xuất Excel ở Story 5.1 (ngày giờ, loại, số tiền, tiền tệ, Tài khoản tiền, Tài khoản tiền đích, tỷ giá, số tiền đích, phí, Danh mục, Danh mục con, ghi chú, Tag; không có cột Quỹ), có nhận diện phiên bản mẫu (FR-57, AD-15, UX-DR351)
**And** thư viện đọc/ghi Excel được chọn và ghi lý do trong story này (Deferred)

**Given** chọn một file đã điền
**When** app đọc trên máy (không gửi file lên máy chủ)
**Then** hiện xem trước: số dòng hợp lệ, từng dòng lỗi kèm lý do, đề xuất ánh xạ hoặc tạo mới Danh mục/Tài khoản tiền chưa có; không ghi gì tới khi xác nhận; file sai định dạng báo "File không đúng định dạng <nguồn>" kèm link tải file mẫu (FR-57, AD-15, UX-DR267)
**And** cột Tài khoản tiền chỉ nhận Tài khoản tiền người nhập được xem (kể cả Quỹ riêng của chính họ); dòng Chuyển khoản bỏ qua cột Danh mục (FR-57, UX-DR338)

**Given** xác nhận nhập và có mạng
**When** ghi
**Then** mỗi dòng có ID UUID v5 `(hid, nguồn, dấu vân tay dòng)`, chỉ-cho-tạo, mang `import_batch_id`, ghi qua `LedgerWriter` theo giới hạn tra cứu Rules; thanh tiến độ "Đang nhập 1.204 / 3.500 dòng", thông báo theo mốc 25% (AD-25, UX-DR267)
**And** nhập lại cùng file, hoặc chạy tiếp sau khi dừng giữa chừng, không tạo Giao dịch trùng; xem trước báo số dòng trùng sẽ bỏ qua (FR-57, UX-DR351)

**Given** mất mạng
**When** ở S35
**Then** nút Nhập tắt kèm lý do "Cần mạng để nhập file"; mất mạng giữa chừng thì báo đúng tình trạng và cho "Thử lại" để chạy tiếp mà không trùng (AD-25, UX-DR252, UX-DR267)

### Story 9.2: Nhập file xuất của Money Manager

As a Chủ hộ đang dùng Money Manager,
I want nhập thẳng file xuất của Money Manager với Tài khoản tiền, Danh mục và Giao dịch nhiều năm,
So that cả nhà chuyển sang OurMoney mà không mất lịch sử.

Định dạng file (Money Manager Android 4.13.3, lấy từ file xuất thật ngày 06/12/2026) ghi ở `docs/money-manager-export-format.md`. File thật chỉ nằm trên máy dev (`local/`, không commit); bộ test dùng file giả cùng định dạng `test/fixtures/money_manager/money_manager_export_sample.xlsx`.

**Acceptance Criteria:**

**Given** file giả `test/fixtures/money_manager/money_manager_export_sample.xlsx` trong bộ test
**When** chọn nguồn "Money Manager" ở S35 và chọn file
**Then** app đọc trên máy (không gửi file lên máy chủ) một sheet 12 cột theo vị trí: ngày giờ (số ngày Excel, giờ địa phương), Tài khoản tiền, Danh mục, Danh mục con, ghi chú, số tiền theo Tiền chính, loại (`Income`/`Expense`/`Transfer-Out`), Tag, Description, số tiền theo tiền tệ của Tài khoản tiền dạng chuỗi (`14000.0`, `2.55E7` hoặc số nguyên), tiền tệ, số tiền theo tiền tệ của Tài khoản tiền dạng số (FR-30)
**And** nhận diện file qua dòng tiêu đề (cột F là mã tiền tệ 3 chữ, hai cột `Account`), không dựa vào ô kích thước của sheet (file thật ghi sai `A1`); file khác định dạng báo "File không đúng định dạng Money Manager" (UX-DR267)
**And** số tiền đọc bằng số thập phân, không qua `double`; `occurred_on` lấy theo ngày địa phương ghi trong file (dòng lúc 23:58 và 00:05 vào đúng ngày của chúng)

**Given** dữ liệu đã đọc
**When** chuyển thành Giao dịch OurMoney
**Then** `Expense`/`Income` thành Chi/Thu trên Tài khoản tiền ở cột B, Danh mục theo khoá (loại, Danh mục, Danh mục con), vì cùng một tên có thể vừa là Danh mục Thu vừa là Danh mục Chi; ghi chú lấy cột Note, cột Description khác rỗng thì nối vào ghi chú trên một dòng mới [ASSUMPTION] (FR-30)
**And** mỗi dòng `Transfer-Out` thành **một** Chuyển khoản nội bộ từ Tài khoản tiền cột B sang Tài khoản tiền có tên ở cột Danh mục, bỏ qua Danh mục (FR-14); file không có dòng chuyển đến nên không có gì để ghép
**And** Danh mục `Modified Bal.` thành Giao dịch điều chỉnh (FR-8): `Income` là điều chỉnh tăng, `Expense` là điều chỉnh giảm
**And** Tài khoản tiền không theo Tiền chính ghi số tiền theo tiền tệ của nó (cột L) và tỷ giá suy ra từ cột F ÷ cột L dạng chuỗi thập phân, qua hàm của `domain/money/` (FR-11); Chuyển khoản giữa hai Tài khoản tiền khác tiền tệ (file chỉ có số tiền phía chuyển đi) lấy số tiền phía nhận theo tỷ giá đó và được đánh dấu "cần kiểm tra" trong xem trước [ASSUMPTION]
**And** mọi số tiền trong file đều dương, loại cho biết chiều; file không có cột phí, số âm hay dấu Trả góp, nên phí cũ và khoản Chi trả góp vào sổ đúng như đã ghi ở Money Manager (khoản Chi thường), không tạo `fee_of` hay kế hoạch Trả góp (Trả góp đang chạy khai lại ở Story 9.3)
**And** dòng thiếu hoặc sai giá trị (ngày, loại, số tiền không đọc được, Tài khoản tiền đích rỗng) hiện trong danh sách dòng lỗi kèm lý do và không được ghi

**Given** xem trước
**When** app liệt kê Tài khoản tiền lấy từ cột B và từ cột Danh mục của dòng `Transfer-Out`
**Then** với mỗi Tài khoản tiền, Chủ hộ chọn gộp vào Tài khoản tiền có sẵn hoặc tạo mới và khai: loại (kể cả Quỹ chung [ASSUMPTION]), nhóm, tiền tệ, Tính vào tổng; tiền tệ đề xuất từ cột Currency, nhưng khi cột F khác cột L mà Currency là Tiền chính (tài khoản tính theo đơn vị như vàng, cổ phiếu) thì app hỏi chứ không tự chọn (FR-30, FR-7, FR-10, FR-11)
**And** app hiện Số dư tính được từ các dòng sẽ nhập của từng Tài khoản tiền; Chủ hộ nhập được Số dư đang thấy trong Money Manager, khi đó số dư ban đầu = số đã nhập − Số dư tính được (file không có số dư ban đầu); bỏ trống thì số dư ban đầu là 0 (FR-7) [ASSUMPTION]
**And** Danh mục và Danh mục con chưa khớp được đề xuất tạo mới hoặc gộp vào cái có sẵn trước khi ghi; chỉ có những Danh mục đã dùng trong ít nhất một Giao dịch (file không có danh sách Danh mục); Danh mục nhập không mang icon (FR-30, FR-12, UJ-1)
**And** dòng Thu ghi vào Danh mục người dùng tự đặt cho tiền có sẵn (ví dụ "Tài sản có sẵn") vẫn nhập là Thu như ở Money Manager

**Given** xác nhận nhập
**When** ghi
**Then** dùng chung bộ máy ghi của Story 9.1 (UUID v5, chỉ-cho-tạo, `import_batch_id`, tiến độ, nhập lại không trùng); file không có ID dòng và nhiều dòng trùng nhau cả thời điểm, nên dấu vân tay dòng gồm mọi cột cộng thứ tự của dòng trong nhóm dòng giống hệt nhau, để nhập lại ra cùng ID mà hai dòng thật giống nhau không bị gộp

**Given** file xuất thật ở `local/money-manager/` trên máy dev (không chạy trên CI, không commit, không ghi nội dung vào log)
**When** Vuong nhập vào một Hộ trên Emulator
**Then** mọi dòng đúng định dạng đều được đọc, và Số dư từng Tài khoản tiền (sau khi khai Số dư Money Manager) khớp Money Manager; kiểm tra tay, ghi kết quả vào spec

### Story 9.3: Danh sách việc cần khai lại sau khi nhập

As a Chủ hộ,
I want sau khi nhập thấy ngay những gì Money Manager không xuất được và phải khai lại,
So that tôi không quên cài đặt thẻ, Trả góp hay Giao dịch định kỳ.

**Acceptance Criteria:**

**Given** một lần nhập Money Manager vừa xong
**When** S35 hiện màn kết thúc
**Then** liệt kê việc cần khai lại, mỗi mục liên kết tới đúng màn: cài đặt thẻ (S25), Tính vào tổng (S25), Chuyển khoản tính như Chi (S25), Trả góp đang chạy (S27 › Gắn Trả góp — x/n tính sẵn, D-5), Giao dịch định kỳ (S32), Mẫu (S31); các mục cho tính năng chưa có (Ngân sách, Ghi chú theo ngày, ảnh) hiện dạng chữ, liên kết được bổ sung khi các epic đó xong (FR-30, UX-DR378)
**And** mục tự đánh dấu đã làm khi màn đích được lưu [ASSUMPTION]

**Given** luồng UJ-1 trên môi trường `dev`
**When** chạy test đầu cuối
**Then** đăng nhập Google → đồng ý → tạo Hộ ngày bắt đầu Kỳ 5 → nhập file Money Manager mẫu, thấy dòng lỗi được chỉ rõ, sửa ánh xạ Danh mục, xác nhận → gửi Lời mời Người ghi → người được mời mở link trên bản web điện thoại, đăng nhập và thấy đúng Số dư các Tài khoản tiền vừa nhập (UJ-1)

### Story 9.4: Hoàn tác một lần nhập

As a Chủ hộ,
I want hoàn tác cả một lần nhập khi phát hiện ánh xạ sai,
So that tôi nhập lại cho đúng mà không phải xoá tay hàng nghìn dòng.

**Acceptance Criteria:**

**Given** S35 có danh sách các lần nhập của Hộ
**When** chọn "Hoàn tác" một lần nhập và xác nhận (hộp thoại nêu số Giao dịch bị xoá)
**Then** mọi bản ghi mang `import_batch_id` đó bị xoá mềm qua `LedgerWriter`; cần mạng; Danh mục/Tài khoản tiền tạo mới trong lần nhập mà không còn Giao dịch nào thì được đề xuất xoá (AD-25, UX-DR201)

**Given** đã hoàn tác
**When** nhập lại cùng file
**Then** các dòng được tạo lại bình thường (xác ghi của lần trước được `restore` hoặc ghi lại theo giao thức AD-12), không bị coi là trùng (AD-12, AD-25)

### Story 9.5: Nhập file sao lưu Money Manager (.mmbak)

As a Chủ hộ đang dùng Money Manager,
I want nhập thẳng file sao lưu `.mmbak` của Money Manager,
So that cả nhà chuyển sang OurMoney với đủ Tài khoản tiền, nhóm, thẻ, Danh mục, Chuyển khoản, phí và Tag mà không phải khai lại hay gõ Số dư.

Thêm 11/12/2026 (Sprint Change Proposal 11/12/2026). Định dạng file (Money Manager Android 4.13.3, phân tích cấu trúc file sao lưu thật ngày 10/12/2026, không đọc nội dung) ở `docs/money-manager-backup-format.md`; mọi điểm gắn `[ASSUMPTION]` ở đó và ở đây Vuong kiểm trên máy (mục "Open questions" của tài liệu). File thật chỉ nằm trên máy dev (`local/`, không commit); bộ test dùng file giả cùng schema `test/fixtures/money_manager/money_manager_backup_sample.mmbak`, sinh bằng `python tool/fixtures/make_money_manager_backup.py` (dữ liệu ngẫu nhiên, seed cố định). Dùng lại màn xem trước và ánh xạ của Story 9.2 và bộ máy ghi của Story 9.1; không đổi Story 9.2 (nguồn Excel vẫn giữ).

**Acceptance Criteria:**

**Given** S35, Chủ hộ, có mạng
**When** chọn nguồn "Money Manager — file sao lưu (.mmbak)" rồi chọn file
**Then** app đọc file **trên máy, chỉ-đọc**: Android mở bản sao tạm trong thư mục cache của app và xoá ngay khi đọc xong (kể cả khi lỗi), web mở từ byte trong bộ nhớ; file không bao giờ được gửi lên máy chủ; bộ đọc SQLite (`sqlite3`, FFI trên Android, WASM trên web) nằm ở `lib/data/import_export/` và chỉ ở đó (`tool/check_imports.dart` thêm `sqlite3` vào danh sách gói chỉ `lib/data/` được import), trả về bản ghi Dart thuần; mọi ánh xạ là hàm thuần trong `lib/domain/import_export/` trả `Result` (AD-1, AD-15, AD-25)
**And** phiên bản `sqlite3` (và `sqlite3_flutter_libs` nếu còn cần) được chọn, kiểm pub.dev và ghi vào bảng Stack của spine cùng lý do; WASM web chỉ tải khi chọn nguồn này (Deferred)
**And** nhận diện file bằng nội dung, không bằng đuôi hay tên: 16 byte đầu `SQLite format 3\0` và có các bảng `INOUTCOME`, `ASSETS`, `ZCATEGORY`, `CURRENCY`, `ASSETGROUP` với đủ cột tài liệu định dạng dùng; file `.xlsx`, zip, SQLite của app khác, file cụt báo "File không đúng định dạng Money Manager" kèm câu hướng dẫn tạo file sao lưu (không có link file mẫu); `user_version` khác 19 mà đủ cột vẫn đọc và xem trước ghi phiên bản `[ASSUMPTION]` (UX-DR267)
**And** unit test trên file giả: đọc đủ 247 dòng `INOUTCOME`, 12 Tài khoản tiền, 12 nhóm, 42 Danh mục, 3 tiền tệ, 2 Tag, 20 cài đặt; một file `.xlsx`, một file SQLite rỗng, một file thiếu cột, một file cụt đều bị từ chối với `Failure` đúng loại

**Given** dữ liệu đã đọc
**When** đổi số tiền và ngày
**Then** số tiền lấy từ chuỗi `IN_ZMONEY` (theo tiền tệ của Tài khoản tiền) đọc bằng số thập phân, kể cả dạng `2.134567E7` và số nguyên `120070`, không qua `double` (bỏ qua cột REAL `AMOUNT_ACCOUNT`); đổi sang đơn vị nhỏ nhất theo số chữ số của tiền tệ, thừa chữ số thập phân là dòng lỗi; `fx_to_main` của dòng khác Tiền chính = `ZMONEY ÷ IN_ZMONEY` dạng chuỗi thập phân qua hàm của `domain/money/` (FR-11, AD-10)
**And** `occurred_on` = `WDATE` (ngày địa phương Money Manager ghi), `occurred_at` = `ZDATE` (epoch ms); dòng lúc 23:59:59.999 và 00:00:00.000 vào đúng ngày của chúng; `ZDATE` không phải khoá (AD-9)
**And** dòng `IS_DEL = 1` bị bỏ qua và đếm trong xem trước `[ASSUMPTION]`

**Given** bảng `CURRENCY`
**When** xem trước phần Tiền tệ
**Then** Tiền chính của file (`MAIN_ISO`) phải trùng Tiền chính của Hộ, khác thì dừng với lý do rõ (FR-11); tiền tệ có mã ISO chưa có trong Hộ được đề xuất thêm làm Tiền tệ phụ với tỷ giá hiện hành = `RATE` (số đơn vị Tiền chính cho 1 đơn vị, cùng chiều `fx_to_main`, chuỗi thập phân), Hộ đã có thì giữ tỷ giá của Hộ (AD-10)
**And** tiền tệ người dùng tự tạo (`INSERT_TYPE 'C'`, `ISO` rỗng, ví dụ đơn vị vàng) — **trước Epic 16**: Chủ hộ chọn cho từng tiền tệ (a) "Để lại" (mặc định): Tài khoản tiền và mọi dòng bằng tiền tệ đó không được ghi, Chuyển khoản giữa nó và Tài khoản tiền khác cũng để lại, xem trước nêu số dòng và Story 9.3 có mục "Tài khoản tiền bằng đơn vị tự tạo đã để lại"; hoặc (b) "Nhập theo giá trị VND": Tài khoản tiền thành Tài khoản tiền Tiền chính, mỗi dòng ghi số tiền `ZMONEY`, số lượng gốc và tên đơn vị nối vào ghi chú `[ASSUMPTION]`; xem trước nói rõ (b) không đổi được thành vàng về sau nếu không Hoàn tác lần nhập (Story 9.4)
**And** **khi Epic 16 đã có** (Loại vàng, mã `XAU-<UNIT>-<UUID v7>`, AD-31): thêm lựa chọn (c) "Thành Loại vàng": Chủ hộ chọn Loại vàng có sẵn hoặc tạo mới, chọn đơn vị và hệ số đổi (ví dụ 1 đơn vị Money Manager = 0,1 chỉ), số lượng đổi qua `domain/money/` không qua `double`; vì ID dòng không phụ thuộc lựa chọn, nhập lại cùng file sau Epic 16 ghi các dòng đã "Để lại" và bỏ qua các dòng đã nhập — đây là cách khuyên dùng; việc thêm (c) thuộc Epic 16 (ghi chú cho Story 16.1/16.2), Story này chỉ bảo đảm (a) không chặn đường đó `[ASSUMPTION]`

**Given** bảng `ASSETGROUP` và `ASSETS`
**When** xem trước phần Nhóm và Tài khoản tiền
**Then** mỗi nhóm thành nhóm Tài khoản tiền của Hộ giữ thứ tự `ORDERSEQ` (gộp được vào nhóm có sẵn cùng tên); loại Tài khoản tiền đề xuất theo `TYPE` của nhóm: 1 Ngân hàng, 2 Thẻ tín dụng, 3 Thẻ ghi nợ, 4 Tiết kiệm, 5 Khoản vay, 6 Ví điện tử `[ASSUMPTION]`, 7 Tiền mặt, 8 Đầu tư, 9 Thấu chi `[ASSUMPTION]`, 10 Bảo hiểm, 11 Tiền mặt, 0 (nhóm tự tạo) hỏi, mặc định Tiền mặt; Chủ hộ sửa được loại, kể cả Quỹ chung (FR-7, FR-10, FR-13)
**And** mỗi Tài khoản tiền mang sẵn từ file: tên, nhóm, tiền tệ, thứ tự (`ORDERSEQ`, trùng thì theo tên), Ẩn khi `ZDATA = '1'` `[ASSUMPTION: có thể là "đã xoá"]`, Chuyển khoản tính như Chi từ `IS_TRANS_EXPENSE` (chỉ khi loại cho phép, FR-50); thẻ tín dụng: Tài khoản tiền thanh toán = `cardAssetUid`, ngày chốt sao kê `CARD_DAY_FIN`, ngày thanh toán `CARD_DAY_PAY` (FR-9); thẻ ghi nợ: tài khoản liên kết = `cardAssetUid` (FR-7); `cardAssetUid` trỏ tới Tài khoản tiền không có hoặc `'0'` là không liên kết; Tính vào tổng mặc định bật, sửa được (`ZDATA2` chưa rõ nghĩa) `[ASSUMPTION]`; Tài khoản tiền không có Giao dịch nào vẫn được đề xuất (mặc định nhập) `[ASSUMPTION]`
**And** gộp vào Tài khoản tiền có sẵn hoặc tạo mới như Story 9.2; Tài khoản tiền tạo mới có số dư ban đầu **0**: file không lưu số dư nào và Số dư Money Manager là tổng các dòng, nên Chủ hộ không phải gõ Số dư; ô "Số dư ở Money Manager" vẫn có để đối chiếu, khác Số dư tính được thì hàng có chip "Lệch" và Chủ hộ chọn ghi phần chênh làm số dư ban đầu hay bỏ qua `[ASSUMPTION]` (FR-7)

**Given** bảng `ZCATEGORY`
**When** xem trước phần Danh mục
**Then** cây Danh mục dựng từ `TYPE` (0 Thu, 1 Chi), `STATUS` (0 cấp cha, 2 cấp con) và `pUid` (`''` hoặc `'0'` là cấp cha), giữ thứ tự `ORDERSEQ`; khớp theo (loại, tên cha, tên con) sau Unicode NFC với Danh mục có sẵn, chưa khớp thì đề xuất tạo mới hoặc gộp như Story 9.2; Danh mục nhập không mang icon (FR-12)
**And** Danh mục chưa dùng được liệt kê trong nhóm "Chưa dùng", mặc định nhập, tắt được cả nhóm; Danh mục đã xoá ở Money Manager (`C_IS_DEL = 1`): còn Giao dịch thì nhập thành Danh mục **đã ẩn** (FR-12), không còn Giao dịch thì không nhập `[ASSUMPTION]`
**And** mã Danh mục `'-4'` (Modified Bal.) không phải Danh mục: dòng mang nó là Giao dịch điều chỉnh

**Given** bảng `INOUTCOME`
**When** chuyển thành Giao dịch OurMoney
**Then** `DO_TYPE '0'`/`'1'` thành Thu/Chi trên Tài khoản tiền `assetUid` với Danh mục `ctgUid`; ghi chú = `ZCONTENT`, `ZDATA` khác rỗng thì nối vào ghi chú trên một dòng mới (như Story 9.2) (FR-14)
**And** `DO_TYPE '3'` và `'4'` ghép theo `txUidTrans` chung thành **một** Chuyển khoản nội bộ từ `assetUid` của dòng `'3'` sang `assetUid` của dòng `'4'`, không có Danh mục; hai dòng khác tiền tệ thì số tiền nguồn từ dòng `'3'`, `to_amount` từ dòng `'4'`, `fx_to_main`/`to_fx_to_main` từ `ZMONEY` của từng dòng (FR-11, FR-14, AD-10); dòng thiếu cặp, cặp nhiều hơn hai dòng hay hai Tài khoản tiền không đối xứng là dòng lỗi
**And** dòng `'1'` có `txUidFee` trùng `txUidFee` của một cặp Chuyển khoản là **phí** của Chuyển khoản đó: bản ghi `fee_of` (`origin: fee`) theo tiền tệ nguồn, giữ Danh mục của dòng phí (AD-8); `txUidFee` không có dòng phí thì bỏ qua (FR-14)
**And** dòng `ctgUid '-4'` thành Giao dịch điều chỉnh (`origin: adjustment`, FR-8): Thu là điều chỉnh tăng, Chi là điều chỉnh giảm; `DO_TYPE '7'` thành điều chỉnh tăng và hiện trong phần "Cần kiểm tra" của xem trước `[ASSUMPTION: Vuong kiểm trên máy]`; `DO_TYPE` khác là dòng lỗi
**And** Tag: mỗi liên kết `TX_TAG` còn sống (`isDel = 0`) tới `TAG` còn sống thêm tên Tag vào mảng Tag của Giao dịch (AD-8); Tag không có liên kết nào chỉ liệt kê trong xem trước (OurMoney không lưu danh sách Tag riêng)
**And** dòng thiếu hoặc sai (Tài khoản tiền, Danh mục không có, số tiền không đọc được, ngày sai dạng) hiện trong danh sách dòng lỗi kèm lý do và không được ghi; Analytics, log, báo lỗi chỉ mang số đếm và mã lỗi, không số tiền, ghi chú, tên (AD-15, AD-17)

**Given** bảng `ZETC`
**When** xem trước phần Cài đặt đề xuất
**Then** mỗi cài đặt có tương ứng là một công tắc, **mặc định tắt**, hiện "hiện tại → Money Manager": ngày bắt đầu Kỳ (`start_day`; 29–31 thì hỏi vì Hộ chỉ nhận 1–28), ngày đầu tuần (`week_start_day`, 1 = Chủ nhật, 2 = Thứ Hai `[ASSUMPTION]`), Carry-over (`carry_over`), Danh mục con (`use_sub_category`); các cài đặt theo Người dùng của Epic 13 (màu Thu/Chi từ `money_color`, màn mở đầu của Sổ từ `main_tab_first_view`) chỉ áp cho chính Chủ hộ `[ASSUMPTION: bảng mã giá trị]`; không bật công tắc nào thì không đổi gì (FR-23, FR-54, FR-12)
**And** các cài đặt không có tương ứng (`month_start_weekend_type`, `card_accounting_type`, `repeat_reflect_type`, SMS, hiển thị) được liệt kê "Không nhập" kèm tên dễ hiểu

**Given** xác nhận nhập
**When** ghi
**Then** dùng bộ máy ghi của Story 9.1 (chỉ-cho-tạo, `import_batch_id` trên mọi bản ghi tạo ra kể cả nhóm, Tài khoản tiền, Danh mục, Tiền tệ phụ, tiến độ, theo mốc 25%, cần mạng, chạy tiếp được); ID là UUID v5 `(hid, "money_manager_backup", bảng, uid của Money Manager)`, Chuyển khoản theo `txUidTrans`, phí theo `(id Chuyển khoản, fee)` (AD-7, AD-25)
**And** nhập lại cùng file, hoặc một file sao lưu mới hơn của cùng máy, không tạo trùng: dòng đã có được bỏ qua và đếm "đã nhập trước", dòng mới được thêm; dòng đã sửa ở Money Manager sau lần nhập trước **không** được cập nhật và xem trước nói rõ điều này `[ASSUMPTION]`
**And** Hộ đã có lần nhập từ file Excel của Money Manager (Story 9.2) thì xem trước cảnh báo "Có thể trùng với lần nhập ngày …" và đề xuất Hoàn tác lần nhập đó trước (Story 9.4), vì hai nguồn có ID khác nhau

**Given** một lần nhập file sao lưu vừa xong
**When** S35 hiện màn kết thúc (Story 9.3)
**Then** danh sách việc cần khai lại ngắn lại: bỏ cài đặt thẻ và Chuyển khoản tính như Chi (đã nhập); Tính vào tổng thành "Kiểm lại Tính vào tổng"; Trả góp đang chạy chỉ hiện khi file có dòng `CARDDIVIDMONTH` > 0 (Trả góp của Money Manager chưa được nhập); Giao dịch định kỳ, Mẫu, Ngân sách, Ghi chú theo ngày chỉ hiện khi bảng `REPEATTRANSACTION`, `FAVTRANSACTION`, `BUDGET`, `MEMO` của file có dòng còn sống; ảnh luôn hiện (file chỉ có đường dẫn ảnh trên máy cũ); thêm mục "Tài khoản tiền bằng đơn vị tự tạo đã để lại" khi có (FR-30, UX-DR378) `[ASSUMPTION]`

**Given** một lần nhập file sao lưu
**When** Hoàn tác ở S35 (Story 9.4)
**Then** mọi bản ghi mang `import_batch_id` đó (Giao dịch, phí, Chuyển khoản) bị xoá mềm; nhóm, Tài khoản tiền, Danh mục, Tiền tệ phụ tạo mới trong lần nhập mà không còn Giao dịch nào được đề xuất xoá như Story 9.4; cài đặt Hộ đã áp không tự đổi lại, màn xác nhận liệt kê chúng để Chủ hộ đổi tay `[ASSUMPTION]`; nhập lại cùng file sau đó tạo lại các dòng bình thường (AD-12, AD-25)

**Given** file giả `test/fixtures/money_manager/money_manager_backup_sample.mmbak`
**When** chạy unit test và contract test trên `memory/` và Emulator
**Then** có test cho: số dòng theo loại; 47 cặp Chuyển khoản thành 47 Chuyển khoản (3 khác tiền tệ giữ đủ hai số tiền); 3 phí thành `fee_of` và một `txUidFee` không có dòng phí bị bỏ qua; 3 dòng Modified Bal. và một `DO_TYPE '7'` thành điều chỉnh; dòng `IS_DEL = 1` bị bỏ; hai dòng giống hệt cùng thời điểm thành hai Giao dịch; Danh mục con đã xoá còn dùng thành Danh mục ẩn; tiền tệ vàng "Để lại" và "Nhập theo giá trị VND"; Tag từ `TX_TAG` (liên kết đã xoá bị bỏ); Số dư từng Tài khoản tiền sau nhập bằng tổng các dòng tính trực tiếp từ file; nhập hai lần ra cùng ID, không trùng; Hoàn tác rồi nhập lại
**And** `integration_test` trên Emulator (web; Android theo chính sách AGENTS.md): S35 › nguồn file sao lưu → chọn file giả → xem trước (có `takeScreenshot` ở phần Tóm tắt, Tài khoản tiền, Cài đặt đề xuất) → Nhập → Home hiện Số dư các Tài khoản tiền đã nhập → danh sách việc cần khai lại rút gọn; file giả sinh lại được bằng `python tool/fixtures/make_money_manager_backup.py`, giống từng byte

**Given** file sao lưu thật ở `local/money-manager/` trên máy dev (không chạy trên CI, không commit, không copy vào test, không ghi nội dung vào log)
**When** Vuong nhập vào một Hộ trên Emulator
**Then** mọi dòng đúng định dạng đều được đọc; **không gõ Số dư Money Manager**, Số dư từng Tài khoản tiền khớp Money Manager trên máy; Vuong trả lời các câu hỏi mở của `docs/money-manager-backup-format.md` (Ẩn hay đã xoá, Tính vào tổng, `DO_TYPE '7'`, mã cài đặt) và kết quả ghi vào spec của story (chỉ kết luận, không số tiền hay tên)

## Epic 10: Ngân sách và xu hướng

Chủ hộ đặt Ngân sách theo Danh mục cho mỗi Kỳ, tự sao từ Kỳ trước; mọi Thành viên xem Ngân sách so với thực chi và xu hướng Thu/Chi qua nhiều Kỳ, kể cả xu hướng của một Danh mục.

**FRs:** FR-26, FR-24 (xu hướng nhiều khoảng) · **Kiến trúc:** AD-2, AD-7 (ID Ngân sách UUID v5), AD-11 · **UX-DR:** UX-DR125, UX-DR156, UX-DR157, UX-DR210, UX-DR211, UX-DR309, UX-DR311, UX-DR360, UX-DR363, UX-DR364, UX-DR376; component `budget-bar`, `chart-frame`, `primary-tabs`
**UX-DR bổ sung (rà độ phủ):** UX-DR130 (D), UX-DR262

### Story 10.1: Đặt Ngân sách theo Danh mục

As a Chủ hộ,
I want đặt hạn mức chi cho từng Danh mục mỗi Kỳ, tự lấy lại hạn mức Kỳ trước,
So that cả nhà biết tháng này được tiêu bao nhiêu cho từng khoản.

**Acceptance Criteria:**

**Given** tab Ngân sách (S18), Chủ hộ bấm "Sửa Ngân sách" (ẩn với người khác)
**When** chọn một Danh mục Chi
**Then** màn con toàn phần (quay lại + "Ngân sách <Danh mục>", không bottom-nav) có Danh mục, Kỳ, `amount-input` + bàn phím số, dòng "Sao từ Kỳ trước: X", nút "Lưu · X" (FR-26, UX-DR364)
**And** lưu vào `budgets/{id}` với ID UUID v5 `(category_id, nhãn Kỳ)`; chỉ Chủ hộ ghi, có test Rules (AD-7, FR-5)

**Given** Kỳ mới chưa có Ngân sách
**When** xem
**Then** hạn mức Kỳ trước hiện làm mặc định với nhãn "Sao từ Kỳ trước", sửa được; giá trị sao chép được tính khi đọc, không lưu; phần dư/vượt không chuyển sang Kỳ sau (FR-26, AD-11)

**Given** Chủ hộ đổi ngày bắt đầu Kỳ (Story 4.1)
**When** xem Ngân sách
**Then** hạn mức đã đặt mỗi Kỳ giữ nguyên, chỉ ranh giới Kỳ đổi (FR-23)
**And** mục "Ngân sách" trong danh sách việc khai lại sau khi nhập (Story 9.3) giờ liên kết tới màn này (UX-DR378)

### Story 10.2: Ngân sách so với thực chi

As a Thành viên,
I want xem mỗi Danh mục đã chi bao nhiêu so với hạn mức,
So that tôi biết khoản nào sắp vượt để điều chỉnh.

**Acceptance Criteria:**

**Given** tab Ngân sách theo `period-selector`
**When** mở
**Then** thứ tự: dòng tóm tắt bằng chữ ("1 Danh mục vượt Ngân sách: Ăn uống, vượt 600.000 ₫") → hàng tổng (đã chi / tổng hạn mức) → mỗi Danh mục có Ngân sách một `budget-bar` ("đã chi / hạn mức" + "Còn X" hoặc "Vượt X", vượt không chỉ dựa vào màu) → Danh mục chưa có Ngân sách ghi "Chưa đặt" → chú thích "Không gồm Quỹ riêng của người khác" → "Xem dạng bảng" (FR-26, UX-DR363, UX-DR210)

**Given** tính thực chi
**When** cộng
**Then** bằng tổng Chi của Danh mục ở tab Báo cáo cùng khoảng: số âm trừ thẳng, quy đổi Tiền chính theo tỷ giá đã lưu, theo quyền xem; Chuyển khoản tính như Chi không vào Ngân sách theo Danh mục; công tắc "Loại Giao dịch điều chỉnh" của tab Báo cáo áp cả cho tab này và ghi "Đã loại Giao dịch điều chỉnh" (FR-26, FR-50, UX-DR364, UX-DR376)

**Given** Sổ › Tổng kết (Story 4.4)
**When** Kỳ có Ngân sách
**Then** hiện bản rút gọn bằng `budget-bar`; không có cảnh báo vượt (FR-29 là P2) (UX-DR359, UX-DR364)
**And** heading "Ngân sách so với thực chi"; không vỡ ở cỡ chữ 200% (UX-DR311, NFR-11)

### Story 10.3: Xu hướng nhiều khoảng

As a Thành viên,
I want xem Thu, Chi, Còn lại qua nhiều Kỳ liên tiếp và xu hướng riêng của một Danh mục,
So that tôi thấy tháng nào chi cao bất thường và khoản nào đang tăng.

**Acceptance Criteria:**

**Given** tab Xu hướng (S17) giờ được bật trong `primary-tabs`
**When** mở
**Then** mỗi Kỳ một nhóm cột Thu/Chi + đường Còn lại, cửa sổ 6 Kỳ kết thúc ở Kỳ đang chọn, `period-selector` lùi/tiến một Kỳ [ASSUMPTION]; dòng tóm tắt bằng chữ ("Chi cao nhất: 05/08 – 04/09, 27.900.000 ₫") + "Xem dạng bảng"; đổi tab không đổi khoảng đang xem (FR-24, UX-DR360, UX-DR211)

**Given** hàng Danh mục đã mở ở tab Báo cáo
**When** chọn "Xem xu hướng"
**Then** sang tab Xu hướng lọc theo Danh mục đó, có chip ✕ để bỏ lọc (FR-24, UX-DR360)

**Given** số liệu xu hướng
**When** tính
**Then** cùng quy tắc tổng của Báo cáo (Chuyển khoản không tính trừ Chuyển khoản tính như Chi, số âm trừ thẳng, Tiền chính, theo quyền xem, tôn trọng công tắc loại Giao dịch điều chỉnh); bằng hàm thuần đọc từ `LedgerStore` (FR-24, AD-2)
**And** bảng so sánh mọi Danh mục qua nhiều Kỳ cạnh nhau không thuộc story này (FR-27, P3)

## Epic 11: Thao tác sổ nâng cao

Sao chép Giao dịch, chọn nhiều và sửa hàng loạt, Ghi chú theo ngày, ảnh hoá đơn (đính kèm lúc offline, tải lên sau), và thao tác bàn phím đầy đủ trên máy tính cho việc đối chiếu.

**FRs:** FR-19, FR-51, FR-52, FR-55 · **Kiến trúc:** AD-3, AD-8, AD-12, AD-19, AD-20, AD-21, AD-22, AD-25 · **UX-DR:** UX-DR151, UX-DR154, UX-DR198, UX-DR199, UX-DR234, UX-DR237–UX-DR239, UX-DR244–UX-DR249, UX-DR254, UX-DR336, UX-DR356, UX-DR357, UX-DR362, UX-DR365; component `batch-action-bar`, `checkbox`, `day-note-card`, `photo-thumb`, `input-chip`
**UX-DR bổ sung (rà độ phủ):** UX-DR131 (E), UX-DR138 (L)

### Story 11.1: Sao chép Giao dịch

As a Chủ hộ hoặc Người ghi,
I want sao chép một Giao dịch, giữ ngày gốc hoặc lấy hôm nay,
So that khoản lặp lại không đều (như đổ xăng) ghi lại nhanh.

**Acceptance Criteria:**

**Given** S12 › menu › "Sao chép"
**When** chọn "Giữ ngày gốc" hoặc "Lấy hôm nay"
**Then** S11 mở với mọi trường đã chép, chưa lưu tới khi bấm Lưu; lưu rồi là Giao dịch độc lập, Người tạo là người sao chép; Người xem không có lựa chọn này (FR-51, UX-DR356)

**Given** Giao dịch gốc có ảnh, Lịch sử sửa, liên kết định kỳ hoặc Trả góp
**When** sao chép
**Then** bản sao không mang các thứ đó (FR-51, UX-DR350)

**Given** gốc là Chuyển khoản vào/ra Quỹ riêng của người khác
**When** sao chép
**Then** bản sao để trống phía Quỹ riêng đó để người sao chép chọn lại Tài khoản tiền (FR-51, FR-13, UX-DR336)

### Story 11.2: Chọn nhiều và sửa hàng loạt

As a Chủ hộ hoặc Người ghi,
I want chọn nhiều Giao dịch (hoặc mọi kết quả lọc) rồi đổi ngày, ghi chú, Tài khoản tiền, Danh mục, Tag hoặc xoá cùng lúc,
So that dọn sổ sau khi nhập hay sửa nhầm hàng loạt không tốn cả buổi.

**Acceptance Criteria:**

**Given** Sổ (mobile) hoặc S14 (desktop)
**When** nhấn giữ một dòng, chọn "Chọn" trong menu ⋮, hoặc dùng hành động "Chọn nhiều" cho trình đọc màn hình (expanded: cột ô chọn luôn hiện)
**Then** vào chế độ chọn; `batch-action-bar` "Đã chọn N" + Đổi ngày · Ghi chú · Tài khoản tiền · Danh mục · Tag · Xoá (compact thay chỗ bottom-nav, hai hàng); thoát bằng ✕, Back hoặc Esc (FR-52, UX-DR198, UX-DR237, UX-DR239)
**And** trên compact/medium ô chọn hiện ở đầu mỗi hàng gọn trong khối `day-group` (thay icon Danh mục, giữ minHeight 56), hàng được chọn nền `surface-container` (`transaction-row.selectedBackground`); tiêu đề ngày không chọn được và không mở form ghi khi đang ở chế độ chọn (Story 4.13, 4.12; UX-DR430)
**And** khi đang tìm/lọc, "Chọn tất cả kết quả" nằm cạnh dòng "N Giao dịch khớp" của `summary-strip` (compact) hoặc dải trên bảng (expanded) và chọn cả dòng chưa cuộn tới (UX-DR238, UX-DR428, UX-DR433)

**Given** lựa chọn có Chuyển khoản vào/ra Quỹ riêng của người khác
**When** hiển thị
**Then** ô chọn của dòng đó tắt, vẫn nhận tiêu điểm và đọc lý do "Không sửa hàng loạt được Giao dịch có Quỹ riêng của Lan" (FR-52, UX-DR199)

**Given** chọn một trường để đổi
**When** mở bộ chọn
**Then** chỉ có giá trị hợp lệ: Danh mục theo loại (Chi cho Chi, Thu cho Thu); Tài khoản tiền chỉ những cái người sửa được xem và chỉ áp cho Thu/Chi; xác nhận "Đổi N Giao dịch, bỏ qua M (lý do)"; Xoá thì "Chuyển N Giao dịch vào Thùng rác (khôi phục trong 30 ngày)" (FR-52, UX-DR357)

**Given** xác nhận
**When** áp
**Then** ghi qua `LedgerWriter`, mỗi Giao dịch bị đổi có một mục Lịch sử sửa, xoá là xoá mềm; thoát chế độ chọn, snackbar "Đã đổi N Giao dịch"; offline có pill; trên 100 Giao dịch thì cần mạng (FR-52, FR-15, AD-25)

### Story 11.3: Ghi chú theo ngày

As a Chủ hộ hoặc Người ghi,
I want ghi chú cho một ngày (như "Sinh nhật mẹ, chi nhiều"),
So that nhìn lại sổ cả nhà hiểu vì sao hôm đó chi khác thường.

**Acceptance Criteria:**

**Given** menu của ô ngày (Lịch) hoặc nút "Tạo" ở Notes (không phải tiêu đề nhóm ngày: từ Story 4.12 chạm tiêu đề ngày là ghi Giao dịch ngày đó, UX-DR426) `[Vuong xác nhận 08/12]`
**When** mở S15 (màn sửa toàn phần)
**Then** nhập ngày, nội dung, màu tuỳ chọn (sáu màu thành hàng ô tròn, mỗi ô có nhãn đọc, kèm "Không màu"); một ngày có nhiều ghi chú; lưu vào `day_notes` qua `LedgerWriter`, ghi được khi offline (FR-55, UX-DR154, UX-DR362)
**And** Chủ hộ, Người ghi tạo/sửa/xoá; mọi Thành viên của Hộ thấy; có test Rules

**Given** Sổ
**When** xem Ngày, Lịch hoặc cách xem Notes (thêm vào `view-switcher`)
**Then** Ngày hiện `day-note-card` ngay dưới tiêu đề nhóm ngày, bên trong khối `day-group` (Story 4.13), cách hàng đầu bằng cùng đường kẻ; Lịch có biểu tượng ghi chú trong ô; Notes liệt kê mọi Ghi chú theo ngày, mới nhất trước, chạm mở S15 (FR-55, UX-DR358, UX-DR359)

**Given** tìm kiếm ở Sổ (Story 4.5)
**When** gõ từ khoá
**Then** tìm cả trong Ghi chú theo ngày (FR-25)
**And** file xuất (Epic 5) có thêm Ghi chú theo ngày; mục tương ứng trong danh sách khai lại sau khi nhập (Story 9.3) giờ có liên kết (FR-31, UX-DR378)

### Story 11.4: Ảnh hoá đơn

As a Chủ hộ hoặc Người ghi,
I want chụp hoặc chọn nhiều ảnh hoá đơn đính kèm Giao dịch, kể cả khi mất mạng,
So that cả nhà xem lại được chứng từ khi cần đối chiếu.

**Acceptance Criteria:**

**Given** S11 chip "Ảnh"
**When** chụp hoặc chọn nhiều ảnh
**Then** hiện hàng `photo-thumb`, xoá được từng ảnh trước khi lưu; ảnh được nén trước khi tải (FR-19, UX-DR365)

**Given** lưu Giao dịch có ảnh
**When** ghi
**Then** mỗi ảnh là một document `attachments/{id}` (`transaction_id`, `status: pending_upload`) cùng vùng với Giao dịch, ghi cùng batch; lưu offline không bị chặn vì ảnh (FR-19, AD-19, AD-8)
**And** service tải ảnh là tác vụ nền theo AD-21: tải lên đường dẫn Storage theo vùng (sổ chung hoặc `private/{membership_id}`), chỉ cập nhật document `attachments` thành `uploaded`, không bao giờ ghi document Giao dịch (AD-19)

**Given** ảnh chờ tải hoặc tải lỗi
**When** xem ở S11, S12
**Then** thu nhỏ có nhãn "Chờ tải", tự tải khi có mạng; lỗi thì "Chưa tải được" + "Thử lại" trên ảnh đó, Giao dịch vẫn lưu (UX-DR254)

**Given** S12 có ảnh
**When** chạm ảnh
**Then** xem toàn màn có Trước / Sau và nhãn "Ảnh 2 trên 5" (vuốt cũng được), "Lưu về máy", "Đóng"; mọi Thành viên được xem Giao dịch đều xem được (FR-19, UX-DR365, UX-DR318)

**Given** Storage Rules
**When** test trên Emulator
**Then** chỉ Thành viên của Hộ đọc được ảnh sổ chung, chỉ người giữ membership đọc được ảnh vùng riêng; mỗi rule ≤ 2 lần đọc document Firestore (AD-19, AD-6)
**And** Giao dịch đổi vùng (Story 6.5) mang ảnh theo trạng thái `pending_move`: chép tệp sang vùng đích rồi xoá bản cũ (AD-22)

### Story 11.5: Thao tác bàn phím trên máy tính

As a Chủ hộ đối chiếu trên laptop,
I want làm mọi việc ở Sổ và form ghi bằng bàn phím,
So that tôi so sổ với sao kê nhanh mà không phải rời tay khỏi bàn phím.

**Acceptance Criteria:**

**Given** bản web expanded
**When** dùng Tab
**Then** Tab đầu tiên là link "Bỏ qua tới bảng Giao dịch"; trong sidebar: household-switcher → "+ Ghi giao dịch" → Trang chủ · Sổ · Báo cáo · Tài khoản · Hộ và Cài đặt (Story 4.19); thứ tự trong Book (đầu trang của Story 4.14): nút đầu trang (Xuất · Chuyển khoản · Giao dịch mới, đã có từ Story 4.11) → khoảng → ô tìm → "Bộ lọc (n)" → chip đang lọc → dải tổng / thẻ tóm tắt theo Tài khoản tiền → thanh chọn nhiều → bảng; Story 4.14 đã làm thứ tự trong đầu trang, story này kiểm lại toàn trang và thêm link bỏ qua (UX-DR244, UX-DR433)

**Given** `book-table`
**When** điều hướng
**Then** một điểm Tab vào bảng; ↑/↓ giữa hàng, Home/End, PageUp/PageDown; tiêu điểm theo cả hàng, hàng đọc thành một câu; Space bật/tắt ô chọn; Enter mở S12 ở ngăn bên; Esc bỏ chọn tất cả; Shift+Tab tới `batch-action-bar` khi có hàng được chọn (UX-DR245, UX-DR246)

**Given** "Bộ lọc (n)" và chip đang lọc
**When** dùng bàn phím
**Then** popover Bộ lọc: ↑/↓ giữa sáu trường, Enter mở menu của trường; trong menu ↑/↓ di chuyển, Space chọn/bỏ, Esc đóng lớp trong cùng và trả tiêu điểm về chỗ đã mở; chip: Enter/Space mở menu của trường; ✕ là nút riêng "Xoá bộ lọc <trường>" (UX-DR247, UX-DR433)

**Given** `record-form-panel`
**When** nhập
**Then** gõ thẳng vào ô số tiền kể cả phép tính bằng bàn phím vật lý; Enter = Lưu khi tiêu điểm không ở ô ghi chú nhiều dòng; Ctrl/Cmd+Enter = Lưu ở mọi trường; sau Lưu hàng mới nằm đúng thứ tự ngày và nhận tiêu điểm (UX-DR234, UX-DR248)

**Given** tiêu điểm không ở ô nhập
**When** gõ `N` hoặc `/`
**Then** `N` mở Giao dịch mới, `/` tới ô tìm (trên compact có bàn phím vật lý: mở ô tìm của Story 4.14); danh sách phím tắt ở menu người dùng › Phím tắt; phần tử nhận tiêu điểm luôn cuộn ra khỏi vùng dính (UX-DR249)

## Epic 12: Nhắc ghi sổ, widget và khoá app

Khoá app bằng PIN hoặc vân tay (PIN trên web), nhắc ghi sổ hằng ngày (Android chạy cả khi offline; web ở mức cố gắng), widget Android ghi nhanh và xem tổng Kỳ, và các lối tắt ghi nhanh từ ngoài app: thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app (Android và bản web đã cài). Mọi lối vào chỉ mở form ghi qua một cổng (AD-28). Story 12.9 (thêm 08/12/2026) cho chủ sản phẩm gửi thông báo chung tới mọi người dùng: thông báo đẩy qua topic FCM và banner ở Home qua Remote Config, mở màn qua danh sách cho phép riêng (AD-29). Xong epic này UJ-2 đủ cả bước mở khoá trên bản web iPhone. Từ Story 4.19 Cài đặt mở từ nút ⚙ "Hộ và Cài đặt" (desktop: mục sidebar cùng tên), nên "Cài đặt › …" trong các story dưới là ⚙ › Cài đặt › …; các mục mới (Bảo mật, Nhắc ghi sổ, Ghi nhanh, Thông báo) là `settings-row` (Story 4.18); lối vào ngoài app không đổi.

**FRs:** FR-2, FR-22, FR-56, FR-61 · **Quyết định:** D-6 · **UJ:** UJ-2 (bước PIN) · **Kiến trúc:** AD-1 (widget, thông báo, ô Cài đặt nhanh không ghi), AD-5 (`sendDueReminders`, `setAnnouncementTopic`), AD-15, AD-17, AD-18, AD-21, AD-28 (lối vào ghi nhanh), AD-29 (thông báo chung) · **UX-DR:** UX-DR145, UX-DR173 (Bảo mật, Nhắc ghi sổ, Ghi nhanh, Thông báo), UX-DR177, UX-DR178, UX-DR272, UX-DR279, UX-DR321, UX-DR339, UX-DR346, UX-DR366–UX-DR368, UX-DR395–UX-DR397, UX-DR416–UX-DR420, UX-DR445–UX-DR449; component `pin-pad`, `widget`, `toggle-switch`, `announcement-banner`
**UX-DR bổ sung (rà độ phủ):** UX-DR179

### Story 12.1: Khoá app bằng PIN hoặc sinh trắc

As a Người dùng,
I want khoá OurMoney bằng PIN hoặc vân tay và chọn sau bao lâu thì hỏi lại,
So that người cầm máy tôi không xem được tài chính nhà tôi.

**Acceptance Criteria:**

**Given** Cài đặt › Bảo mật (S34)
**When** bật khoá
**Then** nhập PIN (4–6 chữ số [ASSUMPTION]) → nhập lại → chọn thời gian hỏi lại (có lựa chọn dài và "Chỉ khi rời app") → bật sinh trắc nếu có (Android: vân tay; web: WebAuthn khi trình duyệt hỗ trợ) (FR-2, UX-DR346, UX-DR321)

**Given** khoá đang bật và hết thời gian
**When** quay lại app
**Then** S6 phủ mọi màn; `pin-pad` có nhãn chữ số, đọc "đã nhập 3 trên 6" (không đọc chữ số); sai PIN báo "PIN không đúng"; sinh trắc tự hỏi khi bật; form đang mở giữ nguyên và hiện lại sau mở khoá (FR-2, UX-DR145, UX-DR272, UX-DR321)
**And** trên web ô PIN nhận dán và trình quản lý mật khẩu [ASSUMPTION]

**Given** khoá đang bật trên Android
**When** mở màn đa nhiệm
**Then** không hiện nội dung tài chính (`FLAG_SECURE`); khoá là màn che, không phải mã hoá (FR-2, AD-15)

**Given** quên PIN
**When** chọn "Quên PIN?"
**Then** đăng nhập lại để đặt PIN mới; dữ liệu trên máy, kể cả Giao dịch chưa đồng bộ, giữ nguyên (FR-2, UX-DR388)
**And** test UJ-2 đầu cuối trên bản web điện thoại: mở app đã ghim → nhập PIN → chạm Mẫu "Đi chợ" → gõ `350000+42000` → lưu offline, thấy dấu chờ đồng bộ → có mạng thì dấu biến mất và máy kia nhận Giao dịch (UJ-2)

### Story 12.2: Nhắc ghi sổ hằng ngày trên Android

As a Chủ hộ hoặc Người ghi dùng Android,
I want một thông báo nhắc ghi sổ mỗi ngày vào giờ tôi chọn, kể cả khi mất mạng,
So that tôi không quên ghi như đã quen với Money Manager.

**Acceptance Criteria:**

**Given** Cài đặt › Nhắc ghi sổ (Chủ hộ, Người ghi; mặc định tắt)
**When** bật công tắc và chọn giờ
**Then** app xin quyền thông báo; cài đặt theo Người dùng và theo thiết bị, lưu ở `users/{uid}/devices/{deviceId}`; hẹn thông báo cục bộ bằng `flutter_local_notifications`, chạy cả khi mất mạng (FR-56, UX-DR366)

**Given** quyền thông báo bị từ chối
**When** mở cài đặt
**Then** công tắc không bật được, có dòng giải thích cách cho phép trong hệ thống (UX-DR279)

**Given** đến giờ
**When** thông báo hiện
**Then** nội dung theo Ngôn ngữ giao diện, không chứa số tiền, tên Tài khoản tiền hay tên Quỹ; chạm mở S11 (qua S6 nếu khoá bật); thông báo có một nút "Ghi ngay" mở S11 tab Chi (FR-56, UX-DR339, UX-DR420)
**And** đăng xuất hoặc rời Hộ thì huỷ nhắc cục bộ (AD-15)

**Given** lối vào ghi nhanh từ ngoài app (AD-28), làm lần đầu ở story này và dùng lại ở Story 12.4, 12.6–12.8
**When** một bề mặt ngoài app (ở đây: chạm nhắc hoặc "Ghi ngay") đưa vào một location
**Then** chỉ location trong danh sách cho phép (`/transaction/new/<expense|income|transfer>`, tuỳ chọn `template`, `source`) được nhận, còn lại về Home; redirect của router (`lib/app/router.dart`) áp cổng: chưa đăng nhập → S1, chưa đồng ý → S2, chưa có Hộ → S3, Người xem hoặc Người ghi tạm khoá → Home + snackbar "Vai trò Người xem không ghi được Giao dịch"; khoá app bật → S6 phủ lên form; app lạnh hay đang chạy nền đều đi đúng; unit test cho danh sách cho phép và cho từng cổng của redirect (FR-2, FR-5, FR-22, FR-56, AD-28, UX-DR419)

**Given** test
**When** chạy
**Then** unit test cho nội dung nhắc và payload của thân thông báo và nút "Ghi ngay" qua fake plugin; bước kiểm tay trên máy Android thật ghi trong Verification: chạm thân, chạm "Ghi ngay" khi app lạnh và đang chạy nền, khoá app bật

### Story 12.3: Nhắc ghi sổ trên bản web

As a người dùng iPhone ghi sổ qua bản web,
I want nhận nhắc ghi sổ như người dùng Android, dù ở mức cố gắng,
So that tôi cũng có nhắc mà không cần app iOS.

**Acceptance Criteria:**

**Given** bản web, Cài đặt › Nhắc ghi sổ
**When** bật công tắc
**Then** xin quyền thông báo của trình duyệt, đăng ký Web Push qua service worker của Story 1.9, lưu token và giờ nhắc ở `users/{uid}/devices/{deviceId}`; chú thích "Có thể trễ hoặc không tới; cần mạng lúc đến giờ" (FR-56, AD-18, UX-DR366)

**Given** Safari iPhone chưa thêm vào màn hình chính hoặc iOS < 16.4
**When** mở cài đặt
**Then** công tắc tắt, lý do đọc được, kèm cách thêm vào màn hình chính (UX-DR279, UX-DR397)

**Given** Command theo lịch `sendDueReminders`
**When** chạy
**Then** đọc các thiết bị đến giờ nhắc và gửi Web Push theo ngôn ngữ ở `users/{uid}`, nội dung không có số tiền hay tên tài khoản; tần suất chạy được chốt và ghi trong story này; ghi log có cấu trúc và `audit_log` (FR-56, AD-5, AD-17)
**And** chạm thông báo mở bản web ở S11 (qua S6 nếu khoá bật); đăng xuất thì xoá token push của thiết bị (AD-15)

### Story 12.4: Widget Android ghi nhanh

As a người ghi sổ dùng Android,
I want widget trên màn hình chính có nút Chi, Thu, Chuyển khoản và các Mẫu hay dùng,
So that tôi ghi một khoản mà không phải tìm app.

**Acceptance Criteria:**

**Given** widget S38 trên màn hình chính Android (kích thước 4×1 chỉ nút, 4×2 có Mẫu [ASSUMPTION])
**When** chạm Chi, Thu hoặc Chuyển khoản
**Then** mở S11 đúng tab qua lối vào ghi nhanh của Story 12.2 (AD-28); mỗi nút có nhãn đọc ("Ghi Chi") (FR-22, UX-DR367, UX-DR419)
**And** nút theo kiểu `quick-record-button` (Story 4.11): Chi là nút chính `primary` / `on-primary`, Thu và Chuyển khoản là nút phụ có viền `outline`, chữ `primary`; màu lấy từ chủ đề màu đang chọn mà app ghi vào kho widget (sáng/tối theo hệ thống), không màu Thu/Chi; mã native không tự đặt màu cố định cho nút [Vuong xác nhận 08/12] (UX-DR87, UX-DR422)

**Given** người dùng chọn hiện tối đa 4 Mẫu [ASSUMPTION]
**When** chạm một Mẫu
**Then** mở S11 điền sẵn, nút Lưu bật nếu Mẫu có số tiền; không lưu thẳng từ widget (D-6: theo HV-14 trong lúc chờ kiểm tra Money Manager) (FR-22, UX-DR367)

**Given** mã native của widget
**When** chạy
**Then** chỉ đọc dữ liệu từ kho widget do app ghi (chỉ từ dữ liệu người đó được xem, không có Quỹ riêng của người khác) và mở form; không bao giờ ghi dữ liệu sổ (AD-1, AD-15, FR-13)

**Given** khoá app bật, hoặc Người xem
**When** chạm nút ghi
**Then** khoá bật: form mở sau khi mở khoá; Người xem không có nút ghi, chỉ tên app + "Chỉ xem" (FR-22, UX-DR367)
**And** đăng xuất thì dọn kho widget (AD-15)

### Story 12.5: Widget Android tổng Kỳ

As a Thành viên dùng Android,
I want widget hiện Thu, Chi, Còn lại của Kỳ hiện tại,
So that liếc màn hình chính là biết tháng này đã chi bao nhiêu.

**Acceptance Criteria:**

**Given** widget S39 (kích thước 2×1, 4×1 [ASSUMPTION])
**When** hiển thị
**Then** Thu, Chi, Còn lại của Kỳ hiện tại kèm dòng Kỳ, theo quy tắc tổng FR-25 (gồm ngoại lệ Chuyển khoản tính như Chi) và quyền xem của người dùng; không gồm Quỹ riêng của người khác; không gồm Carry-over [ASSUMPTION — UX-Q18]; chạm mở Home (FR-22, UX-DR368)

**Given** khoá app bật
**When** xem widget
**Then** không hiện số tiền, chỉ "Mở khoá để xem" (FR-22, UX-DR368)

**Given** có Giao dịch mới (kể cả từ máy khác)
**When** app cập nhật kho widget
**Then** widget làm mới số liệu khi app chạy hoặc đồng bộ; bản web không có widget (FR-22)

### Story 12.6: Thông báo ghi nhanh trên thanh thông báo Android

As a Chủ hộ hoặc Người ghi dùng Android,
I want một thông báo luôn nằm trên thanh thông báo với nút Chi, Thu, Chuyển khoản,
So that kéo thanh thông báo xuống là ghi được một khoản, không phải tìm app.

**Acceptance Criteria:**

**Given** Cài đặt › Ghi nhanh › "Thông báo ghi nhanh" (S34; chỉ app Android; chỉ Chủ hộ và Người ghi; mặc định tắt [ASSUMPTION]; cài đặt theo thiết bị, lưu trên máy, không đồng bộ [ASSUMPTION])
**When** bật công tắc
**Then** app dùng chung luồng xin quyền thông báo của Story 12.2: Android 13+ hiện câu giải thích trước rồi mới xin `POST_NOTIFICATIONS`; cho phép → thông báo S44 hiện ngay; từ chối → công tắc về tắt, dòng "Cần cho phép thông báo để hiện nút ghi nhanh" + nút "Mở cài đặt hệ thống" (FR-22, UX-DR416, UX-DR279)

**Given** thông báo S44
**When** hiện
**Then** dùng `flutter_local_notifications` trên kênh riêng "Ghi nhanh" mức quan trọng thấp (không âm thanh, không rung, không huy hiệu), `ongoing`; tiêu đề "OurMoney", nội dung "Chạm để ghi một khoản" và ba nút "Chi", "Thu", "Chuyển khoản"; không có số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ hay tên Hộ (FR-22, AD-15, UX-DR339, UX-DR416)

**Given** người dùng chạm một nút hoặc chạm thân thông báo
**When** app mở
**Then** đi qua lối vào ghi nhanh (AD-28): nút → S11 đúng tab, thân → S11 tab Chi [ASSUMPTION]; khoá app bật thì S6 trước rồi mới tới form; không ghi gì từ thông báo (FR-22, FR-2, AD-1, AD-28)

**Given** công tắc đang bật
**When** máy khởi động lại, app được cập nhật, hoặc người dùng vuốt bỏ thông báo (Android 14+ cho vuốt bỏ mọi thông báo không phải foreground service) rồi mở app
**Then** khởi động lại và cập nhật: một `BroadcastReceiver` Kotlin (`BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`) hiện lại thông báo với nhãn theo ngôn ngữ app đã lưu trên máy lúc bật, không đọc dữ liệu sổ; vuốt bỏ: thông báo hiện lại lần mở app kế tiếp, không hiện lại ngay [ASSUMPTION] (FR-22, AD-1)

**Given** quyền thông báo hoặc kênh "Ghi nhanh" bị tắt trong cài đặt hệ thống sau khi đã bật
**When** mở lại S34
**Then** công tắc hiện tắt kèm lý do và nút "Mở cài đặt hệ thống"; không xin quyền lặp lại mỗi lần mở app (UX-DR279, UX-DR416)

**Given** đăng xuất, rời Hộ, bị xoá khỏi Hộ, xoá tài khoản, hoặc Vai trò đổi thành Người xem hay Người ghi tạm khoá
**When** app xử lý thay đổi đó
**Then** gỡ thông báo và tắt công tắc trên máy; Người xem không thấy mục "Thông báo ghi nhanh" (FR-5, AD-15, UX-DR419)

**Given** đổi Ngôn ngữ giao diện
**When** công tắc đang bật
**Then** thông báo được hiện lại với nhãn ngôn ngữ mới; nút có nhãn đọc "Ghi Chi", "Ghi Thu", "Ghi Chuyển khoản" (FR-43, UX-DR416)

**Given** test
**When** chạy
**Then** unit test cho dịch vụ thông báo ghi nhanh qua fake plugin (bật, tắt, gỡ khi đăng xuất và khi đổi Vai trò, nội dung không có dữ liệu sổ) và widget test cho công tắc và luồng quyền (cho phép, từ chối, bị tắt sau); bước kiểm tay trên máy Android thật ghi trong Verification: Android 13 và 14+, ba nút mở đúng tab, khoá app bật, khởi động lại máy, cập nhật app (`flutter install` đè), vuốt bỏ rồi mở app; Money Manager 4.13.3 có ghi nhanh từ thanh thông báo hay không: chưa rõ, ghi kết quả kiểm tra vào spec [ASSUMPTION: kiểm tra trên máy đang dùng MM]

### Story 12.7: Ô Cài đặt nhanh "Ghi Chi" trên Android

As a người ghi sổ dùng Android,
I want một ô trong bảng Cài đặt nhanh (kéo thanh thông báo xuống) mở thẳng form ghi Chi,
So that ghi khoản chi chỉ cần kéo xuống và chạm một lần.

**Acceptance Criteria:**

**Given** `TileService` Kotlin "Ghi Chi" (S45) khai trong `AndroidManifest.xml`, icon đơn sắc Material Symbols Rounded, nhãn theo ngôn ngữ app
**When** người dùng thêm ô từ bảng sửa Cài đặt nhanh, hoặc từ Cài đặt › Ghi nhanh › "Thêm ô vào Cài đặt nhanh" (Android 13+ dùng `requestAddTileService`; máy cũ hơn hiện hướng dẫn thêm tay) [ASSUMPTION]
**Then** ô xuất hiện trong bảng Cài đặt nhanh; ô là nút hành động, không phải công tắc, nên luôn ở trạng thái không bật (FR-22, UX-DR417) [ASSUMPTION: một ô "Ghi Chi", không có bộ chọn loại]

**Given** người dùng chạm ô
**When** máy đang khoá màn hình
**Then** `unlockAndRun` mở khoá máy trước; rồi ô mở app bằng intent tường minh tới `MainActivity` mang location `/transaction/new/expense?source=tile` (Android 14+ qua `startActivityAndCollapse(PendingIntent)`); lối vào ghi nhanh (AD-28) đưa tới S11 tab Chi, qua S6 nếu khoá app bật; mã Kotlin không đọc, không ghi dữ liệu sổ (FR-22, FR-2, AD-1, AD-28)

**Given** chưa đăng nhập, chưa có Hộ, Người xem hoặc Người ghi tạm khoá
**When** bảng Cài đặt nhanh hiện ô
**Then** app ghi cờ "được ghi" vào kho trên máy mỗi khi trạng thái đăng nhập hay Vai trò đổi; cờ tắt thì ô ở trạng thái không dùng được, dòng phụ "Chỉ xem" (Android 10+); chạm vẫn mở app, và cổng của AD-28 đưa về đúng màn (đăng nhập, tạo Hộ, hoặc Home kèm thông báo) (FR-5, AD-15, AD-28, UX-DR419)

**Given** đăng xuất, rời Hộ hoặc xoá tài khoản
**When** app dọn dữ liệu trên máy
**Then** cờ "được ghi" bị xoá cùng kho widget (AD-15)

**Given** test
**When** chạy
**Then** unit test cho việc app ghi cờ "được ghi" theo trạng thái đăng nhập và Vai trò; bước kiểm tay trên máy Android thật ghi trong Verification: thêm ô bằng cả hai cách, chạm khi màn hình khoá và mở, khoá app bật, Người xem, Android 13 và 14+

### Story 12.8: Lối tắt ghi nhanh trên biểu tượng app (Android và bản web)

As a người ghi sổ,
I want nhấn giữ biểu tượng OurMoney để thấy "Ghi Chi", "Ghi Thu", "Chuyển khoản" và ghim chúng ra màn hình chính,
So that tôi bắt đầu ghi ngay từ biểu tượng app, trên Android lẫn bản web đã cài.

**Acceptance Criteria:**

**Given** app Android, package `quick_actions` (§Stack)
**When** người dùng đã đăng nhập, có Hộ và được ghi (Chủ hộ, Người ghi không tạm khoá)
**Then** app đặt ba lối tắt động "Ghi Chi", "Ghi Thu", "Chuyển khoản" (icon từ drawable của app, nhãn theo Ngôn ngữ giao diện, đặt lại khi đổi ngôn ngữ); nhấn giữ biểu tượng app thấy ba lối tắt, kéo ra để ghim lên màn hình chính được (FR-22, UX-DR418)

**Given** người dùng chạm một lối tắt (trong menu hoặc đã ghim)
**When** app mở (lạnh hoặc đang chạy nền)
**Then** `type` của lối tắt là location `/transaction/new/<kind>?source=shortcut`; lối vào ghi nhanh (AD-28) mở S11 đúng tab, qua S6 nếu khoá app bật (FR-22, FR-2, AD-28)

**Given** đăng xuất, rời Hộ, xoá tài khoản, hoặc Vai trò đổi thành Người xem hay Người ghi tạm khoá
**When** app xử lý thay đổi đó
**Then** gỡ các lối tắt động; lối tắt đã ghim không gỡ được nên khi chạm thì cổng của AD-28 đưa về đăng nhập hoặc Home kèm thông báo "Vai trò Người xem không ghi được Giao dịch" (FR-5, AD-15, AD-28, UX-DR419)

**Given** bản web cài như app (Story 1.9), `web/manifest.json`
**When** build
**Then** manifest có `shortcuts` "Ghi Chi" và "Ghi Thu" (`url` `/transaction/new/expense?source=pwa`, `/transaction/new/income?source=pwa`; icon 96×96 PNG có `purpose`); tên tiếng Việt vì manifest không theo Ngôn ngữ giao diện [ASSUMPTION]; Android Chrome hiện khi nhấn giữ biểu tượng; iPhone không hỗ trợ, không có gì thay thế ở P1 (FR-21, FR-22, UX-DR418)

**Given** mở URL lối tắt của bản web lúc đã cài, kể cả khi offline sau lần mở đầu tiên
**When** trang tải
**Then** service worker trả vỏ app cho điều hướng tới đường dẫn đó; router áp cùng cổng AD-28 (chưa đăng nhập, chưa có Hộ, Người xem, PIN web khi khoá bật) (FR-21, AD-18, AD-28)

**Given** test
**When** chạy
**Then** unit test cho việc đặt và gỡ lối tắt qua fake `QuickActions` theo đăng nhập, Vai trò, ngôn ngữ, và cho handler biến `type` thành location; test đọc `web/manifest.json` kiểm `shortcuts` trỏ đúng route có trong router; automation test (`integration_test`, Emulator, web) mở app ở `/transaction/new/income?source=pwa` → thấy S11 tab Thu, và với Người xem → Home kèm thông báo, có `takeScreenshot`; bước kiểm tay trên máy Android thật: ba lối tắt, ghim, chạm khi app lạnh và đang chạy nền, khoá app bật; Chrome Android với bản web đã cài: hai lối tắt

### Story 12.9: Thông báo chung từ OurMoney (đẩy và trong app)

As a chủ sản phẩm (Vuong, người vận hành OurMoney),
I want gửi một thông báo tới mọi người dùng bằng thông báo đẩy và bằng banner ở Home, soạn và hẹn giờ trên Firebase Console, không viết code hay dựng máy chủ cho mỗi lần gửi,
So that tôi báo được tin mới, và sau này chạy flash sale cho Gói trả phí dễ dàng.

**Acceptance Criteria:**

**Given** app Android đã đăng nhập (có Hộ hay chưa), cài đặt "Thông báo từ OurMoney" đang bật (mặc định bật [ASSUMPTION])
**When** app khởi động, đăng nhập xong, hoặc đổi Ngôn ngữ giao diện
**Then** `firebase_messaging` đăng ký máy vào đúng một topic theo Ngôn ngữ giao diện, `announcements_vi` hoặc `announcements_en` (đổi ngôn ngữ: huỷ topic cũ rồi đăng ký topic mới); topic thuộc project Firebase của flavor nên `dev` và `prod` tách sẵn; việc đăng ký không cần quyền thông báo, không đọc dữ liệu sổ; mọi Vai trò đều nhận: Chủ hộ, Người ghi, Người ghi tạm khoá, Người xem (FR-61, AD-29)
**And** thêm `firebase_messaging` nếu Story 12.3 chưa thêm (cùng dòng FlutterFire với `firebase_core` 5.2.0, kiểm pub.dev, ghi vào §Stack của spine); chỉ `lib/services/impl/` import nó (AD-1)

**Given** bản web, đã đăng nhập, cài đặt đang bật, quyền thông báo của trình duyệt đã cho (qua nhắc ghi sổ của Story 12.3 hoặc qua công tắc của story này)
**When** app có token Web Push của thiết bị ở `users/{uid}/devices/{deviceId}` (Story 12.3)
**Then** app gọi Command `setAnnouncementTopic` (`deviceId`, `enabled`, `language`) viết bằng `defineCommand` (kiểm đăng nhập, `server_updated_at`, một dòng `audit_log` không có token, log có cấu trúc); Command chỉ đọc token từ document thiết bị **của chính người gọi**, không nhận token từ client, rồi gọi Admin SDK `subscribeToTopic` / `unsubscribeFromTopic`; token đổi → gọi lại; token Web Push được giữ khi nhắc ghi sổ **hoặc** thông báo chung cần nó, tắt cả hai thì xoá như Story 12.3 (FR-61, FR-21, AD-5, AD-18, AD-29)
**And** Safari iPhone chưa thêm vào màn hình chính hoặc iOS < 16.4: không có thông báo đẩy, chỉ có banner (UX-DR397, UX-DR446)

**Given** ⚙ › Cài đặt (S34), nhóm mới "Thông báo" ngay sau Ghi nhanh (sau Nhắc ghi sổ khi Ghi nhanh ẩn) [ASSUMPTION: vị trí], một `settings-row` công tắc "Thông báo từ OurMoney" (en "News from OurMoney") với dòng phụ "Tin mới và ưu đãi từ OurMoney. Không chứa dữ liệu sổ của bạn."; mọi Vai trò; app Android và bản web
**When** tắt hoặc bật lại
**Then** huỷ hoặc đăng ký topic (Android trên máy; web qua `setAnnouncementTopic`); cài đặt theo thiết bị như FR-56 [ASSUMPTION]: Android lưu trên máy, web lưu `announcements_enabled` ở `users/{uid}/devices/{deviceId}` (nếu Rules của `devices` có danh sách trường: thêm trường và test Rules); đổi khi offline thì lưu ngay, đăng ký/huỷ chạy lại khi có mạng; công tắc chỉ tắt thông báo đẩy, banner vẫn hiện (FR-61, UX-DR441, UX-DR446)

**Given** chưa có quyền thông báo (Android 13+ `POST_NOTIFICATIONS`, hoặc trình duyệt)
**When** mở S34
**Then** app không bao giờ xin quyền lúc khởi động chỉ vì thông báo chung; công tắc hiện tắt kèm dòng "Cần cho phép thông báo để nhận tin từ OurMoney"; chạm bật → luồng xin quyền dùng chung của Story 12.2 (câu giải thích "OurMoney cần quyền thông báo để gửi tin mới và ưu đãi. Thông báo không chứa dữ liệu sổ của bạn." → hộp thoại hệ thống); từ chối, hoặc quyền hay kênh "Thông báo chung" bị tắt sau đó → dòng `field-error` + "Mở cài đặt hệ thống", không hỏi lại tự động (FR-56, FR-61, UX-DR279, UX-DR446)

**Given** app Android
**When** khởi động hoặc đổi Ngôn ngữ giao diện
**Then** có kênh `announcements` tên "Thông báo chung" (en "Announcements"), mức quan trọng mặc định [ASSUMPTION], riêng với kênh nhắc ghi sổ và kênh "Ghi nhanh"; `AndroidManifest.xml` đặt `com.google.firebase.messaging.default_notification_channel_id` = `announcements` để tin gửi từ Console khi app ở nền vào đúng kênh; icon nhỏ đơn sắc dùng chung với nhắc (FR-61, AD-29, UX-DR447)
**And** tin tới khi app đang mở được hiện bằng `flutter_local_notifications` trên cùng kênh, cùng tiêu đề, nội dung và dữ liệu [ASSUMPTION]

**Given** thông báo chung có custom data `announcement_id` và tuỳ chọn `route`
**When** người dùng chạm (app lạnh, chạy nền hay đang mở; web: `notificationclick` trong service worker đưa tab app lên hoặc mở tab mới, chỉ với đường dẫn cùng origin)
**Then** một hàm duy nhất trong `lib/app/` (cạnh hàm của AD-28) kiểm `route` theo danh sách cho phép của AD-29: `/home`, `/book`, `/reports`, `/accounts`, `/plan` với tuỳ chọn `offering=<id>` (`[A-Za-z0-9_-]{1,64}`); thiếu, lạ, có scheme, host hay query khác → `/home`; rồi đi qua `redirect` của router (chưa đăng nhập → S1, chưa đồng ý → S2, chưa có Hộ → S3; khoá app bật → S6 phủ trước); `/plan` khi chưa có màn Gói trả phí (FR-33, P3) → `/home`, không báo lỗi; không bao giờ mở URL ngoài app (FR-61, AD-28, AD-29, UX-DR447)

**Given** Remote Config (đọc qua `FeatureFlags` của Story 1.10) có các khoá của AD-29: `announcement_id`, `announcement_title_vi|_en`, `announcement_body_vi|_en`, `announcement_cta_label_vi|_en`, `announcement_route`, `announcement_start`, `announcement_end`, `announcement_audience`
**When** thêm khoá vào app
**Then** mỗi khoá có mặc định đóng gói (`announcement_id` trống = không banner, `announcement_audience` = `all`, còn lại trống) trong `featureFlagDefaults` và `remoteconfig.template.json` (test hiện có giữ hai bên bằng nhau); Android nhận thay đổi thời gian thực (`onConfigUpdated`), web theo khoảng fetch của Story 1.10 (FR-36, FR-61, AD-14, AD-29)

**Given** khoá hợp lệ, giờ máy trong [`announcement_start`, `announcement_end`) (trống = không giới hạn phía đó), Gói của Hộ đang mở khớp `announcement_audience`, và `announcement_id` chưa bị ẩn trên máy này
**When** mở Home
**Then** `announcement-banner` hiện dưới Period card và dưới banner đề xuất từ AI (nếu có), trên "Ghi nhanh" (thứ tự của Story 4.15; nút ghi nhanh của Story 4.11 vẫn ở màn đầu ở 360 × 800, cỡ chữ 100%); expanded hai cột: cột trái, cùng vị trí; gồm icon `campaign`, tiêu đề, nội dung, nút CTA `button-text` (chỉ khi có nhãn và route hợp lệ), nút ✕; chữ theo Ngôn ngữ giao diện, bộ `_en` trống thì dùng bộ `_vi` (FR-61, FR-43, UX-DR445, UX-DR448)
**And** một banner tại một thời điểm, chỉ ở Home; không bao giờ chặn thao tác, không có ở S11, S6, S7 hay màn khác (FR-61)

**Given** `announcement_audience`
**When** đánh giá
**Then** `all` → mọi người; `free` → Hộ đang mở ở Gói Miễn phí; `paid` → Hộ có Gói trả phí; Gói đọc qua port Gói của Hộ, P1–P2 luôn Miễn phí (như adapter `ThemeEntitlement`), nên `paid` chưa hiện cho ai trước P3; giá trị lạ → không banner; đổi Hộ → đánh giá lại (FR-33, FR-61, AD-29)

**Given** giá trị Remote Config sai: `announcement_id` không khớp `[a-z0-9_-]{1,40}`, tiêu đề hoặc nội dung trống, tiêu đề > 60, nội dung > 160, nhãn CTA > 24 ký tự, ngày không đọc được hay thiếu múi giờ, start ≥ end
**When** app đọc
**Then** không hiện banner (không hiện nửa vời), không crash, ghi một cảnh báo không có nội dung qua `ErrorReporter`; route sai chỉ ẩn nút CTA; văn bản hiện là chữ thường: không HTML, không Markdown, không link tự động, ký tự điều khiển bị bỏ (FR-61, AD-29)

**Given** banner đang hiện
**When** chạm ✕ (nhãn đọc "Ẩn thông báo")
**Then** banner biến mất ngay; `announcement_id` vào danh sách đã ẩn trên máy (giữ 20 mã gần nhất [ASSUMPTION]), không đồng bộ giữa các máy [ASSUMPTION]; mã đó không hiện lại trên máy này, mã mới thì hiện; tiêu điểm sang phần kế tiếp ("Ghi nhanh") (FR-61, UX-DR449)
**And** chạm CTA mở route qua cùng hàm kiểm của AD-29, không tự ẩn banner [ASSUMPTION]
**And** quá `announcement_end`, hoặc chủ sản phẩm xoá `announcement_id` → banner biến mất khi Home dựng lại hoặc app trở lại foreground

**Given** mất mạng
**When** mở Home
**Then** dùng cấu hình Remote Config đã nhận gần nhất và giờ máy; chưa nhận lần nào → mặc định đóng gói, không banner; CTA vẫn mở màn trong app (NFR-1, FR-61)

**Given** banner, flash sale
**When** `announcement_route` là `/plan?offering=<id>`
**Then** mã offering của RevenueCat được chuyển nguyên cho màn Gói trả phí khi màn đó có (P3, FR-33): offering có trong RevenueCat → dùng, không có → offering mặc định; story này không thêm RevenueCat, chỉ kiểm và truyền tham số; chỉ `lib/services/impl/` import RevenueCat (FR-33, FR-61, AD-1, AD-29)

**Given** dữ liệu đi ra
**When** gửi thông báo hay ghi thống kê
**Then** nội dung giống nhau cho mọi người nhận, không có dữ liệu sổ của ai (số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ, Hộ); giá Gói trả phí được phép; sự kiện Analytics `announcement_banner_shown` (một lần mỗi mã mỗi phiên), `announcement_banner_dismissed`, `announcement_cta_tapped`, `announcement_push_opened` chỉ mang tham số `announcement_id`, chỉ gửi sau khi đồng ý (AD-17), web không gửi vì không có Analytics (FR-61, AD-15, AD-17, CR-1)

**Given** đăng xuất hoặc xoá tài khoản
**When** app dọn dữ liệu trên máy
**Then** Android huỷ topic; web xoá token push (Story 12.3, nên mất cả topic); danh sách đã ẩn giữ lại vì không phải dữ liệu người dùng [ASSUMPTION]; rời Hộ hay đổi Vai trò không đổi topic (AD-15, AD-29)

**Given** banner và hàng S34
**When** hiển thị ở sáng/tối, mọi chủ đề màu miễn phí, màn 360, cỡ chữ 200%
**Then** chỉ dùng token sẵn có (`surface-container-low`, `outline-variant`, `primary`, `on-surface`, `on-surface-variant`, `label-lg`, `body-md`); `design_tokens_test` giữ nguyên số token màu và typography; `contrast_test` đạt cho cặp chữ của banner ở mọi chủ đề; chữ xuống dòng, không cắt; vùng chạm ✕ và CTA ≥ 48; trình đọc màn hình đọc banner thành một vùng "Thông báo từ OurMoney. <tiêu đề>. <nội dung>", CTA là nút theo nhãn; banner không phải live region [ASSUMPTION] (UX-DR445, UX-DR449, NFR-11)

**Given** test
**When** chạy
**Then** unit test: danh sách cho phép (mọi route hợp lệ, lạ, có scheme/host, query lạ, `offering` sai dạng), đọc và kiểm khoá Remote Config (độ dài, ngày, múi giờ, audience, ngôn ngữ, bộ `_en` trống), quyết định hiện banner với đồng hồ giả (trước, trong, sau khoảng; đã ẩn; Gói), dịch vụ topic qua messaging giả (bật, tắt, đổi ngôn ngữ, đăng xuất), sự kiện Analytics chỉ có `announcement_id`; widget test: banner (hiện, ✕, CTA, sáng/tối, 200%, semantics) và hàng S34 (cho phép, từ chối, bị tắt sau, iPhone chưa thêm vào màn hình chính); test design-md cho `announcement-banner`; golden Home có banner, compact sáng và tối (Windows; Linux ở bước QA); Command test `setAnnouncementTopic` qua `firebase-functions-test` trên Firestore Emulator với messaging Admin giả (chỉ token của chính người gọi, `audit_log` không có token); không test nào gọi FCM, Remote Config hay RevenueCat thật
**And** automation test (`integration_test`, Emulator, `FeatureFlags` giả có thông báo hợp lệ): Home thấy banner (`takeScreenshot`) → chạm CTA `/book` → Sổ → quay lại → ✕ → banner mất (`takeScreenshot`), khởi động lại vẫn không hiện; messaging giả đưa một lần chạm thông báo có `route=/plan?offering=flash_test` → Home (chưa có màn Gói); bước kiểm tay trong Verification: trên `dev`, gửi tin thử từ Firebase Console tới topic `announcements_vi` và tới token máy thử; app ở nền, đang mở, đã tắt; chạm mở đúng màn; Chrome máy tính nhận Web Push

**Given** sổ tay vận hành
**When** story xong
**Then** có `docs/announcements.md` (tiếng Anh như `docs/firebase-environments.md`), ngắn: gửi thông báo đẩy trên Firebase Console › Messaging cho `dev` và `prod` (topic `announcements_vi` / `announcements_en`, kênh Android `announcements`, custom data `announcement_id` và `route`, hẹn giờ, luôn thử trên `dev` trước; gửi trên `prod` do Vuong làm); đặt banner bằng Remote Config (bảng khoá, giới hạn độ dài, định dạng ngày có múi giờ, nhóm nhận, điều kiện nền tảng nếu cần, xuất bản, gỡ); chạy flash sale (tạo offering trong RevenueCat → `announcement_route` `/plan?offering=<id>` và `announcement_audience` `free` → chiến dịch đẩy cùng `announcement_id` và `route` → hết hạn hoặc gỡ; trước P3 `/plan` về Home); quy tắc nội dung (không dữ liệu người dùng, không link ngoài) (FR-61, AD-16, AD-29)

## Epic 13: Tinh chỉnh theo thói quen

Những tinh chỉnh nhỏ cho giống Money Manager mà gia đình đang quen: chọn màu Thu/Chi, màn mở đầu của Sổ, độ trong suốt widget, xoá gợi ý ghi chú. P1 chỉ phát hành khi đủ cả tầng này (Q14). Các mục Cài đặt mới dùng `settings-row` (Story 4.18): chọn màu Thu/Chi và màn mở đầu là hàng "tên / giá trị" mở sheet chọn; màu Thu/Chi áp cả cho `summary-strip` và tổng trên tiêu đề ngày (Story 4.13).

**FRs:** FR-16 (đặt lại gợi ý ghi chú), FR-22 (độ trong suốt widget), FR-25 (màu Thu/Chi, màn mở đầu) · **Kiến trúc:** AD-3 (`users/{uid}`) · **UX-DR:** UX-DR4, UX-DR173 (Hiển thị, Xoá gợi ý ghi chú), UX-DR188, UX-DR320, UX-DR359, UX-DR368
**UX-DR bổ sung (rà độ phủ):** UX-DR135 (I)

### Story 13.1: Chọn màu Thu và Chi

As a Người dùng,
I want đổi màu hiển thị Thu và Chi theo thói quen của mình,
So that tôi đọc sổ nhanh như đã quen trên Money Manager.

**Acceptance Criteria:**

**Given** Cài đặt › Hiển thị (S34)
**When** mở "Màu Thu/Chi"
**Then** chọn từ bộ cặp màu định sẵn, không có bộ chọn màu tự do; mỗi cặp có tông chữ đạt 4.5:1 và tông biểu tượng đạt 3:1 trên `surface` và `surface-container-lowest` ở cả sáng lẫn tối; không cho Thu và Chi trùng cặp; xem trước `+5.000.000 ₫` / `−392.000 ₫` ở cả hai chế độ; có "Khôi phục mặc định" (FR-25, UX-DR4, UX-DR320)
**And** bộ cặp màu cụ thể được dựng và kiểm độ tương phản bằng test trong story này, trên nền của mọi chủ đề chọn được (Story 1.11)

**Given** chọn một cặp
**When** áp
**Then** đổi ngay ở mọi nơi dùng `income`/`income-text`/`expense`/`expense-text` (Sổ, Home, báo cáo, biểu đồ), không tải lại; lưu ở `users/{uid}` nên đồng bộ theo Người dùng trên mọi thiết bị, không đổi màu của người khác trong Hộ (FR-25, UX-DR173)
**And** dấu `+`/`−` vẫn luôn có, không chỉ dựa vào màu (UX-DR319)

### Story 13.2: Chọn màn mở đầu của Sổ

As a Người dùng,
I want chọn Sổ mở ở cách xem Ngày hay Lịch,
So that mỗi lần mở Sổ tôi thấy ngay cách xem tôi hay dùng.

**Acceptance Criteria:**

**Given** Cài đặt › Hiển thị › "Màn mở đầu của Sổ"
**When** chọn Ngày hoặc Lịch
**Then** lưu ở `users/{uid}`; lần đầu mở tab Sổ trong phiên, `view-switcher` mở ở cách xem đã chọn; mặc định là Ngày [ASSUMPTION] (FR-25, UX-DR188, UX-DR359)
**And** trên desktop (S14 không có bộ chuyển cách xem) cài đặt này không ảnh hưởng

### Story 13.3: Độ trong suốt widget

As a người dùng Android,
I want chỉnh độ trong suốt của widget,
So that widget hợp với hình nền màn hình chính của tôi.

**Acceptance Criteria:**

**Given** Cài đặt › Hiển thị trên app Android
**When** chỉnh độ trong suốt widget
**Then** cả widget ghi nhanh (S38) và widget tổng (S39) đổi theo; chữ và nút trên widget vẫn đạt độ tương phản tối thiểu ở mọi mức trong suốt cho phép (FR-22, UX-DR368)
**And** mục này ẩn trên bản web (UX-DR173)

### Story 13.4: Xoá lịch sử gợi ý ghi chú

As a Người dùng,
I want xoá lịch sử gợi ý ghi chú của mình,
So that những ghi chú cũ, gõ nhầm không còn hiện ra mỗi lần tôi ghi.

**Acceptance Criteria:**

**Given** Cài đặt › "Xoá gợi ý ghi chú"
**When** xác nhận (hộp thoại nói việc này chỉ xoá gợi ý của riêng mình, không xoá ghi chú trên Giao dịch)
**Then** xoá `users/{uid}/note_suggestions` của Người dùng đó; gợi ý của người khác trong Hộ không đổi; ô Ghi chú ở S11 bắt đầu gợi ý lại từ các ghi chú dùng sau đó (FR-16, UX-DR173)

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

## Epic 15: Đám tiệc — chi phí, Khách mời và Tiền mừng

Gia đình ghi lại từng Đám tiệc (cưới, đám hỏi, sinh nhật, đầy tháng/thôi nôi, tân gia, tang lễ…): Ngân sách dự kiến, khoản Chi và Thu gắn Đám tiệc (Giao dịch thật trong sổ), danh sách Khách mời và Tiền mừng; xem tổng kết Thu, Chi, Tổng (Thu − Chi) và biểu đồ; nhập Khách mời và Chi phí từ file Excel mẫu, xuất một Đám tiệc ra Excel. Yêu cầu của chủ sản phẩm, 08/12/2026 (sprint-change-proposal-2026-12-08-party-book.md). Chỉ có ở OurMoney, không theo Money Manager. Chạy sau Epic 14 (Vuong xác nhận 08/12).

**Quyết định của Vuong (08/12/2026):** (1) Sổ đi đám để backlog, không là story của epic này; epic chỉ có Tra cứu Khách mời để đáp lễ. (2) Không nói "lời/lỗ" ở đâu cả: tổng kết hiện Thu, Chi và **Tổng = Thu − Chi** có dấu, dương màu Thu (`income-text`), âm màu Chi (`expense-text`), 0 trung tính — cặp màu người dùng chọn (Story 13.1). (3) Mọi khoản Thu, Chi của Đám tiệc là Giao dịch thường trên Tài khoản tiền hay Quỹ thật sự nhận/trả tiền, tính vào Số dư của nó, hiện trong Sổ và mọi Báo cáo; ở đó dòng gọn như dòng thường (Danh mục, ghi chú) cộng một `event-chip` tên Đám tiệc; mọi chi tiết chỉ ở màn Đám tiệc (S49). (4) Cả Hộ, kể cả Người xem, thấy Đám tiệc và danh sách Khách mời. (5) Epic 15 chạy sau Epic 14. (6) Quà hiện vật hay vàng của Khách mời: "Cho phép chỉ ghi chú hoặc tính chung vào tài khoản loại vàng" — ở epic này quà hiện vật (kể cả vàng) **chỉ là ghi chú**, không vào Thu, Tổng hay tổng Tiền mừng; vàng mừng theo số lượng vào Tài khoản vàng là Story 16.5 (Epic 16).

**FRs:** FR-62, FR-63, FR-64, FR-65 (và phần mở rộng của FR-24, FR-25, FR-31) · **UJ:** UJ-7 · **NFR:** NFR riêng của Đám tiệc (PRD §4.17), NFR-1, NFR-11 · **Kiến trúc:** AD-2, AD-3, AD-6, AD-7, AD-8, AD-11, AD-12, AD-15, AD-20, AD-21, AD-25, AD-30 · **UX-DR:** UX-DR497–UX-DR502, UX-DR456, UX-DR457, UX-DR464; component `event-card`, `event-chip`, `event-summary`, `guest-row`, `chart-frame`, `budget-bar`, `primary-tabs`, `input-chip`, `filter-chip`

**Quy tắc chung của epic:** không có Command mới; mọi lần ghi Đám tiệc, Khách mời và Giao dịch gắn Đám tiệc đi qua `LedgerWriter`; mọi tổng là hàm thuần trong `domain/events/`; Analytics, log, báo cáo lỗi không mang tên Đám tiệc, địa điểm, tên hay Tiền mừng của Khách mời; mỗi màn có bố cục compact và expanded; mỗi story có unit test, widget test, golden (Windows; Linux ở bước QA của epic) cho component mới, và bước `integration_test` với `takeScreenshot` ở các bước đáng xem. **Giao diện (Calm Layers, Sprint Change Proposal 11/12/2026):** epic chạy sau Epic 19; màn mới dùng widget của Story 19.2 — nhóm nội dung là `GroupedList` (tiêu đề nhóm ngoài thẻ, hàng trong thẻ trắng), nút phụ `TonalButton`, hành động xoá trong `DangerZone` bằng `DangerTonalButton`, bộ chọn chế độ `SegmentedControl`, ô nhập lõm; không `OutlinedButton`, không token màu mới (DESIGN Quy tắc Calm Layers, UX-DR486–UX-DR491).

### Story 15.1: Dữ liệu Đám tiệc, Khách mời và liên kết Giao dịch

As a Thành viên được ghi,
I want Đám tiệc, Khách mời và liên kết giữa Giao dịch với Đám tiệc được lưu theo đúng giao thức của sổ,
So that mọi màn Đám tiệc sau này ghi được khi mất mạng, đồng bộ đúng và không ai vượt quyền.

**Acceptance Criteria:**

**Given** `lib/domain/events/`
**When** dựng entity
**Then** có entity freezed `Event` (`eventType` sealed theo khoá cố định `wedding | engagement | birthday | first_month | housewarming | funeral | other` kèm `eventTypeLabel` khi loại tự gõ, `name`, `startsOn`, `endsOn?`, `venue`, `vendorNotes`, `notes`, `budget` là `Money?`, `budgetItems`, `status` `planned | done`) và `EventGuest` (`eventId`, `name`, `relation`, `gift` là `Money` ≥ 0, `companions` 0–99, `attendance` `yes | no | unknown`, `giftVia?` `cash | transfer`, `giftInKind?` (chữ ≤ 200, chỉ ghi chú), `note`, `importBatchId?`); `Transaction` thêm `eventId?`; hàm kiểm hợp lệ trả `Result<T, Failure>` theo giới hạn độ dài và khoảng giá trị của AD-30 (FR-62, FR-64, AD-1, AD-30)
**And** `toString` của `Event`, `EventGuest` không chứa tên, địa điểm, ghi chú, quan hệ hay số tiền, có test giữ quy tắc (AD-15)

**Given** `LedgerWriter` và `LedgerStore`
**When** tạo, sửa, xoá mềm, khôi phục một Đám tiệc hoặc Khách mời, kể cả lúc mất mạng
**Then** `LedgerWriter` dựng đúng một DTO cho mỗi collection `events`, `event_guests` (giữ trường lạ), ghi đủ trường AD-12 vào sổ chung; xoá một Đám tiệc là một batch một document, không ghi Khách mời hay Giao dịch nào; `LedgerStore` nghe hai collection mới bằng listener delta `server_updated_at` và đối soát như các collection khác (AD-12, AD-20, AD-21, AD-30)
**And** contract test chung trên `memory/` và Firestore Emulator: "ghi Đám tiệc / Khách mời offline → hiện ngay trong store", "xoá Đám tiệc → Khách mời ẩn, Giao dịch giữ `event_id`", "khôi phục → Khách mời hiện lại"

**Given** một Giao dịch Thu hoặc Chi, ở sổ chung hoặc trong Quỹ riêng của chính người ghi
**When** ghi kèm `event_id`
**Then** `LedgerWriter` ghi `event_id` ở đúng vùng (AD-3); Chuyển khoản và phí (`fee_of`) không bao giờ mang `event_id`; sửa một Giao dịch không làm mất `event_id` (AD-8, AD-30)

**Given** `firestore.rules`
**When** chạy `test/rules/` trên Emulator
**Then** có test cho từng điều kiện: Chủ hộ và Người ghi tạo, sửa, xoá, khôi phục được `events` và `event_guests`; Người xem, Người ghi tạm khoá, người ngoài Hộ và Thành viên đã rời bị từ chối; sai kiểu, quá độ dài, enum lạ, số tiền không phải số nguyên hoặc âm, `budget_items` quá 50 phần tử, `gift_in_kind` không phải chuỗi hoặc quá 200 ký tự bị từ chối; `transactions.event_id` (cả hai vùng) là chuỗi ≤ 36 hoặc null, bị từ chối trên Chuyển khoản và trên bản ghi có `fee_of`; Rules không tra Đám tiệc còn sống (AD-6, AD-12, AD-30)

**Given** hàm thuần `eventTotals` trong `domain/events/`
**When** tính từ một Đám tiệc, Khách mời và Giao dịch của `LedgerStore` theo quyền xem của người xem
**Then** trả: Thu (Thu đã ghi sổ), Chi (Đã chi), Tổng = Thu − Chi (có dấu), tổng Tiền mừng theo danh sách Khách mời, chênh lệch, Còn lại hoặc Vượt so với Ngân sách, số Khách mời, số người dự (Khách mời có đến cộng người đi cùng), phân bổ Chi theo Danh mục, Tiền mừng theo quan hệ, Ngân sách so với thực chi theo `budget_items.category_id`; đi qua `ledgerVisibility` / `balanceContribution` và hàm quy đổi của `domain/money/`; không lưu gì (FR-65, AD-10, AD-11)
**And** unit test cho: quà hiện vật (`giftInKind`) không vào tổng nào, Chi âm (hoàn tiền) trừ vào Đã chi, Giao dịch Tiền tệ phụ quy đổi về Tiền chính, Giao dịch đã xoá không tính, khoản Chi trong Quỹ riêng của người khác không có trong tổng của người xem, Danh mục đã xoá giải theo `effectiveCategoryId` (AD-27), Khách mời của Đám tiệc đã xoá không tính
**And** hàm suy ra danh sách gợi ý loại và quan hệ (cố định + đã dùng trong Hộ, bỏ trùng không phân biệt hoa thường) có unit test (AD-30)

**Given** `deleteHousehold`
**When** chạy test Command sẵn có trên Emulator
**Then** test có thêm assert rằng `events` và `event_guests` của Hộ bị xoá cứng cùng cây Hộ (AD-5, AD-30)

### Story 15.2: Tạo, sửa và xem danh sách Đám tiệc

As a Chủ hộ hoặc Người ghi,
I want tạo một Đám tiệc với loại, ngày, địa điểm, dịch vụ, Ngân sách và các khoản dự kiến, rồi xem lại mọi Đám tiệc ở một chỗ,
So that cả nhà cùng theo dõi một đám cưới hay tang lễ từ lúc chuẩn bị tới lúc xong.

**Acceptance Criteria:**

**Given** hub "Hộ và Cài đặt" (compact/medium: nút ⚙ trên thanh trên; expanded: mục sidebar "Hộ và Cài đặt"; Story 4.19)
**When** mở mục "Đám tiệc" (giữa Cài đặt Hộ và Danh mục; route `/household/events`, màn con của hub theo UX-DR444) [ASSUMPTION: UX-Q29]
**Then** S48 hiện hai nhóm `GroupedList` **Sắp tới** (ngày gần nhất trước) và **Đã qua / Đã xong** (mới nhất trước), mỗi hàng là `event-card` trong thẻ của nhóm (icon loại, tên, loại · ngày · địa điểm, `row-tag` trạng thái); Hộ chưa có Đám tiệc → `empty-state` "Chưa có Đám tiệc nào." kèm "Tạo Đám tiệc" (FR-62, UX-DR497, UX-DR456)
**And** Người xem và Người ghi tạm khoá không thấy nút tạo, sửa, xoá (ẩn, không mờ) (FR-5)

**Given** Chủ hộ hoặc Người ghi chạm "Tạo Đám tiệc"
**When** điền S50: chọn loại từ chip (Cưới, Đám hỏi, Sinh nhật, Đầy tháng/Thôi nôi, Tân gia, Tang lễ, Khác) hoặc "Loại khác…" gõ tên, tên, ngày tổ chức (và ngày kết thúc tuỳ chọn), địa điểm, dịch vụ nhận tiệc và liên hệ, Ngân sách dự kiến theo Tiền chính, các khoản dự kiến (tên, Danh mục Chi tuỳ chọn, số tiền), ghi chú, rồi Lưu
**Then** Đám tiệc được ghi qua `LedgerWriter`, kể cả khi mất mạng (hàng có `pending-pill`); loại tự gõ hiện lại làm gợi ý ở lần tạo sau; ngày kết thúc trước ngày tổ chức, tên trống, quá 50 khoản dự kiến báo lỗi bằng `field-error` (FR-62, UX-DR499, AD-30)

**Given** một Đám tiệc có ngày tổ chức đã qua
**When** mở S48
**Then** hàng ghi "Đã qua" cho tới khi người dùng chọn "Đánh dấu đã xong" (`TonalButton`) ở S50; Đám tiệc đã xong vẫn sửa được và "Mở lại" được (FR-62) [ASSUMPTION]

**Given** chạm một hàng ở S48
**When** S49 mở
**Then** S49 là màn con của hub (toàn màn, quay lại, không bottom-nav, như mọi màn con của hub; mở từ `event-chip` cũng vậy): thanh trên quay lại + tên + menu ⋮ (Sửa, cùng các mục của story sau), đầu màn loại, ngày, trạng thái, địa điểm (chạm mở đủ thông tin, dịch vụ, ghi chú); `primary-tabs` **Tổng quan · Chi phí · Khách mời**; ở story này tab Tổng quan hiện Ngân sách và các khoản dự kiến, hai tab còn lại hiện `empty-state` cho tới Story 15.3, 15.4; expanded hai cột (UX-DR498)

**Given** S50 của một Đám tiệc đã có
**When** chạm "Xoá Đám tiệc" (`DangerTonalButton` trong nhóm "Vùng nguy hiểm" cuối S50, cách xa nút Lưu) và xác nhận `confirm-dialog` ("12 Giao dịch đã gắn vẫn ở lại Sổ. Khôi phục được trong 30 ngày.")
**Then** Đám tiệc bị xoá mềm (một document); nó biến khỏi S48 và có trong S48 › ⋮ › "Đám tiệc đã xoá", nơi Khôi phục được trong 30 ngày (FR-62, AD-12, AD-30)

**Given** trình đọc màn hình và cỡ chữ 200%
**When** dùng S48, S49, S50 ở 360 px
**Then** mọi hàng có nhãn đọc đủ (tên, loại, ngày, trạng thái), không cắt chữ, vùng chạm ≥ 48 (NFR-11)

**Given** `integration_test` trên Emulator (web; Android theo chính sách AGENTS.md)
**When** chạy
**Then** luồng: ⚙ › Đám tiệc → S48 trống → tạo Đám tiệc → hàng ở nhóm Sắp tới → S49 → sửa → xoá → khôi phục; có `takeScreenshot` ở S48 trống, S50, S49

### Story 15.3: Gắn khoản Thu, Chi vào Đám tiệc

As a Thành viên được ghi,
I want chọn Đám tiệc ngay khi ghi một khoản Chi hay Thu, và lọc Sổ, Báo cáo theo Đám tiệc,
So that chi phí đám cưới nằm đúng trong sổ mà tôi vẫn tách được nó khỏi chi tiêu thường ngày.

**Acceptance Criteria:**

**Given** S11 tab Chi hoặc Thu
**When** chạm `input-chip` "Đám tiệc" (cạnh Tag, Ảnh)
**Then** picker hiện Đám tiệc chưa xoá: Sắp tới trước, rồi 5 Đám tiệc gần nhất, có ô tìm; chọn xong chip ghi "Đám tiệc · Cưới Hà"; bỏ chọn được; tab Chuyển khoản không có chip, và đổi sang Chuyển khoản thì bỏ Đám tiệc đã chọn kèm dòng nhắc (FR-63, UX-DR502, AD-30)
**And** sửa, sao chép Giao dịch giữ Đám tiệc; Lưu ghi `event_id` qua `LedgerWriter`, chạy offline

**Given** một Giao dịch có `event_id`
**When** hiện ở Sổ (mọi cách xem), Home › Giao dịch gần đây, S12, bảng S14
**Then** dòng giữ đúng dạng của Giao dịch thường (Danh mục, ghi chú, Tài khoản tiền hay Quỹ, số tiền) và chỉ thêm một `event-chip` (icon `celebration` + tên Đám tiệc), chạm mở S49; không hiện Khách mời, Ngân sách hay tổng của Đám tiệc trên dòng; Đám tiệc đã xoá hiện "<tên> (đã xoá)" và không chạm được (FR-63, UX-DR502, UX-DR456; Vuong xác nhận 08/12)
**And** khoản Thu, Chi gắn Đám tiệc tính vào Số dư của Tài khoản tiền hay Quỹ ghi trên Giao dịch, vào tổng Sổ, Period card và mọi tab Báo cáo (bộ lọc mặc định "Tất cả") như mọi Giao dịch; có unit test so tổng có và không có `event_id` cho cùng dữ liệu (FR-63, AD-11)

**Given** S49 tab Chi phí
**When** mở
**Then** liệt kê mọi Thu/Chi gắn Đám tiệc mà người xem thấy, gom theo ngày bằng khối `day-group` và `transaction-row` như Sổ (Story 4.13, UX-DR430), tổng Thu và Chi ở đầu; khoản dự kiến chưa có Giao dịch hiện hàng mờ "Dự kiến · 120.000.000 ₫" với "Ghi vào sổ" (mở S11 tab Chi điền sẵn tên làm ghi chú, Danh mục, số tiền, Đám tiệc); nút "Ghi khoản chi" mở S11 tab Chi với Đám tiệc đã chọn (FR-63, UX-DR498) [ASSUMPTION: khoản dự kiến coi là đã ghi khi có Giao dịch gắn Đám tiệc cùng Danh mục]

**Given** Sổ hoặc S14
**When** dùng trường lọc **Đám tiệc** trong sheet / popover Bộ lọc (sau Tag, chọn nhiều; Bộ lọc thành bảy trường, chip chỉ hiện khi đang lọc — Story 4.14, UX-DR432, UX-DR433)
**Then** kết quả chỉ gồm Giao dịch gắn các Đám tiệc đã chọn, AND với chip khác, "Tổng của kết quả" theo cùng quy tắc (FR-25, FR-63)

**Given** S16 Báo cáo
**When** đặt bộ lọc Đám tiệc "Không tính Đám tiệc" hoặc một Đám tiệc
**Then** mọi tab breakdown và tổng chỉ tính Giao dịch theo lựa chọn đó; chú thích phạm vi ghi "Không gồm N Giao dịch của Đám tiệc" khi loại trừ; mặc định "Tất cả" và giữ trong phiên như các bộ lọc khác (FR-24, FR-63, UX-DR502) [ASSUMPTION]

**Given** xuất sổ (Story 5.1, 5.2)
**When** xuất Excel/CSV và JSON
**Then** Excel/CSV có thêm cột "Đám tiệc" (tên) ở **cuối**, nên 14 cột đầu của file mẫu nhập (Story 9.1) không đổi và nhập Excel theo mẫu bỏ qua cột này; JSON có `events`, `event_guests` và `event_id` trên Giao dịch, kèm `schema_version`; theo quyền xem (FR-13, FR-31, AD-15, AD-30)

**Given** Lan ghi một khoản Chi gắn "Cưới Hà" từ Quỹ riêng của mình
**When** Minh mở S49 và Sổ
**Then** Minh không thấy dòng đó và tổng của Minh không gồm nó; S49 của Lan có nó (FR-13, UX-DR457)

**Given** `integration_test`
**When** chạy
**Then** luồng: S11 chọn Đám tiệc → Lưu → dòng có `event-chip` → chạm mở S49 tab Chi phí → Báo cáo lọc "Không tính Đám tiệc"; có `takeScreenshot` ở picker Đám tiệc, dòng Sổ, S49 tab Chi phí

### Story 15.4: Khách mời và Tiền mừng

As a Chủ hộ hoặc Người ghi,
I want ghi danh sách Khách mời với quan hệ, Tiền mừng, số người đi cùng, có đến hay không — kể cả ghi thật nhanh lúc bóc phong bì,
So that nhà mình biết ai đã mừng bao nhiêu và tra lại được khi đi đáp lễ.

**Acceptance Criteria:**

**Given** S49 tab Khách mời
**When** mở
**Then** có dải tóm tắt (N Khách mời · M người dự · tổng Tiền mừng), ô tìm theo tên, quan hệ, ghi chú, `filter-chip` Quan hệ và Có đến, sắp xếp Tên · Tiền mừng · Quan hệ · Mới thêm, danh sách `guest-row` cuộn ảo hoá; expanded là bảng sắp xếp theo tiêu đề cột (FR-64, UX-DR498, UX-DR456)
**And** với 1.000 Khách mời, cuộn và tìm không giật trên máy Android tầm trung (đo trong test hiệu năng widget hoặc kiểm tay, ghi vào spec) [ASSUMPTION]

**Given** Chủ hộ hoặc Người ghi chạm "Thêm Khách mời"
**When** điền S51: họ tên, quan hệ (chip gợi ý theo loại Đám tiệc — Bạn cô dâu, Bạn chú rể chỉ ở Cưới, Đám hỏi — cộng quan hệ đã dùng trong Hộ, cộng "Khác…" gõ tên), Tiền mừng (ô số tiền, phím `000`, có thể 0), số người đi cùng (− 0 +), Có đến (`SegmentedControl` Có · Không · Chưa rõ; mặc định Chưa rõ trước ngày tổ chức, Có từ ngày tổ chức), hình thức nhận (`SegmentedControl` Tiền mặt · Chuyển khoản, chạm lại để bỏ trống), quà hiện vật (chữ tuỳ chọn ≤ 200, ví dụ "1 bộ chén", "2 chỉ vàng"), ghi chú
**Then** Khách mời được ghi qua `LedgerWriter`, kể cả khi mất mạng; quan hệ tự gõ hiện lại làm gợi ý; họ tên trống hoặc quá dài báo `field-error` (FR-64, UX-DR500, AD-30) [ASSUMPTION: mặc định Có đến]

**Given** một Khách mời có quà hiện vật
**When** xem tab Khách mời, tổng kết và Tra cứu Khách mời
**Then** ô Quà hiện vật có chú thích "Chỉ ghi chú, không tính vào Tiền mừng"; `guest-row` hiện icon `redeem` + chữ quà ở dòng 2; quà không vào Tiền mừng, Thu, Tổng hay số chênh; Tra cứu Khách mời hiện quà cạnh Tiền mừng ("mừng 500.000 ₫ + 1 bộ chén") (FR-64, UX-DR464; Vuong 08/12: chỉ ghi chú, vàng vào Tài khoản vàng ở Story 16.5)

**Given** S51 ở chế độ Thêm nhanh
**When** chạm "Lưu và thêm tiếp"
**Then** sheet giữ mở, xoá các ô trừ quan hệ vừa chọn, tiêu điểm về Họ tên, trình đọc màn hình đọc "Đã thêm <tên>"; ghi 10 Khách mời liên tiếp không cần rời sheet (FR-64, UX-DR500)
**And** họ tên gợi ý từ Khách mời các Đám tiệc khác của Hộ kèm "đã mừng 500.000 ₫ ở Cưới Hà"; trùng tên trong cùng Đám tiệc hiện cảnh báo nhưng vẫn lưu được

**Given** một hàng Khách mời
**When** chạm hàng, hoặc nhấn giữ (menu ⋮ ở expanded) → Xoá
**Then** chạm mở S51 để sửa; Xoá là xoá mềm, có snackbar Hoàn tác 5 giây (FR-64, AD-12)

**Given** S48
**When** dùng Tra cứu Khách mời và gõ một tên
**Then** kết quả gồm Khách mời khớp ở mọi Đám tiệc chưa xoá: "Nguyễn Văn An · Bạn chú rể — mừng 500.000 ₫ ở Cưới Hà (20/03/2027)"; chạm mở S49 tab Khách mời lọc tên đó; tìm không phân biệt dấu và hoa thường (FR-64, UX-DR497) [ASSUMPTION: không phân biệt dấu]

**Given** Người xem hoặc Người ghi tạm khoá
**When** mở tab Khách mời
**Then** xem, tìm, lọc được; không có nút thêm, sửa, xoá (FR-5)

**Given** Khách mời được ghi
**When** app gửi Analytics, log hay báo lỗi
**Then** không sự kiện nào chứa họ tên, quan hệ, ghi chú hay Tiền mừng; có test cho bộ lọc của `ErrorReporter` với entity Khách mời (AD-15, AD-30)

**Given** `integration_test`
**When** chạy
**Then** luồng: S49 tab Khách mời trống → Thêm nhanh 3 Khách mời → tìm → sắp xếp theo Tiền mừng → sửa Có đến → xoá rồi Hoàn tác → Tra cứu Khách mời ở S48; có `takeScreenshot` ở S51, danh sách, Tra cứu

### Story 15.5: Tổng kết, đối chiếu Tiền mừng và biểu đồ của một Đám tiệc

As a Thành viên,
I want xem một Đám tiệc đã chi bao nhiêu so với Ngân sách, nhận bao nhiêu Tiền mừng, Tổng Thu trừ Chi là bao nhiêu, kèm biểu đồ,
So that cả nhà nhìn lại đám cưới bằng con số rõ ràng.

**Acceptance Criteria:**

**Given** S49 tab Tổng quan
**When** mở
**Then** `event-summary` hiện **Thu** (tổng Thu gắn Đám tiệc), **Chi** (tổng Chi gắn Đám tiệc) và **Tổng = Thu − Chi** theo Tiền chính, có dấu: dương `+` màu `income-text`, âm `−` màu `expense-text`, 0 màu trung tính (`on-surface`), theo cặp màu Thu/Chi người dùng chọn (Story 13.1); rồi Ngân sách, Còn lại hoặc Vượt, Tiền mừng đã ghi sổ, số Khách mời, số người dự, `budget-bar` Ngân sách so với Đã chi, chú thích "Không gồm Quỹ riêng của người khác"; mọi số lấy từ `eventTotals` (Story 15.1), không số nào được lưu (FR-65, AD-11, AD-30, UX-DR456)
**And** Đám tiệc không có Ngân sách thì bỏ dòng Ngân sách, Còn lại và `budget-bar`; chưa có Giao dịch thì Tổng hiện "—"
**And** không chuỗi ARB nào của Đám tiệc (`vi`, `en`) chứa "lời", "lỗ", "lãi", "profit", "loss"; có test quét các khoá ARB của Đám tiệc giữ quy tắc này (Vuong xác nhận 08/12)

**Given** tổng Tiền mừng theo danh sách Khách mời khác Tiền mừng đã ghi sổ
**When** xem Tổng quan
**Then** dải đối chiếu ghi "Danh sách Khách mời: 268.000.000 ₫ · Đã ghi sổ: 250.000.000 ₫ · Chênh 18.000.000 ₫" và `TonalButton` "Ghi phần chênh vào sổ" (Chủ hộ, Người ghi); chạm → nếu Khách mời có hình thức nhận thì đề xuất tách theo Tiền mặt / Chuyển khoản, rồi mở S11 tab Thu điền sẵn số tiền, Đám tiệc và Danh mục Thu đã dùng lần trước cho Tiền mừng của Đám tiệc này (lần đầu để trống; Chủ hộ có "Tạo Danh mục Tiền mừng" trong picker); không tự ghi gì khi chưa bấm Lưu (FR-64, UX-DR498) [ASSUMPTION]
**And** chênh âm (đã ghi sổ nhiều hơn danh sách) chỉ hiện dòng thông tin, không có nút

**Given** tab Tổng quan có dữ liệu
**When** xem biểu đồ
**Then** có ba `chart-frame`: Chi theo Danh mục (donut, màu `chart-1`… theo thứ tự như Báo cáo), Ngân sách so với thực chi theo khoản dự kiến (chỉ khi có khoản dự kiến; các `budget-bar` xếp dọc), Tiền mừng theo quan hệ (thanh ngang, nhãn quan hệ · số người · tổng); mỗi khung có dòng tóm tắt bằng chữ ("Chi lớn nhất: Nhà hàng 150.000.000 ₫, 64%") và bảng số liệu đọc được bằng trình đọc màn hình; nhãn và chú giải chỉ dùng Thu, Chi, Tổng (FR-65, NFR-11, UX-DR456)

**Given** S48
**When** danh sách hiện
**Then** mỗi `event-card` có Tổng (Thu − Chi) có dấu, dương màu Thu, âm màu Chi, 0 trung tính (chưa có Giao dịch: "—"), tính bằng cùng `eventTotals` (FR-62, UX-DR456)

**Given** Lan có khoản Chi gắn Đám tiệc trong Quỹ riêng
**When** Minh và Lan cùng mở Tổng quan
**Then** số của Minh không gồm khoản đó, số của Lan gồm nó; chú thích luôn hiện ở cả hai (FR-13, UX-DR457)

**Given** một Đám tiệc có 1.000 Khách mời và 200 khoản Chi
**When** mở Tổng quan trên máy Android tầm trung
**Then** tổng kết và biểu đồ hiện trong ≤ 1 giây (NFR riêng của Đám tiệc; test hiệu năng `eventTotals` trong unit test, kiểm tay trên máy thật ghi vào spec) [ASSUMPTION]

**Given** golden test
**When** chạy
**Then** có golden cho `event-summary` (Tổng dương, Tổng âm, Tổng bằng 0, không Ngân sách), `event-card`, `guest-row`, ba biểu đồ, ở chế độ sáng và tối, cỡ chữ 100% và 200%

**Given** `integration_test`
**When** chạy
**Then** luồng: Đám tiệc có khoản Chi và Khách mời → Tổng quan thấy chênh → "Ghi phần chênh vào sổ" → Lưu → chênh về 0, Thu và Tổng đổi; có `takeScreenshot` ở Tổng quan trước và sau, và ở biểu đồ

### Story 15.6: Nhập và xuất Excel cho Đám tiệc

As a Chủ hộ hoặc Người ghi,
I want tải file Excel mẫu, điền Khách mời và Chi phí rồi nhập vào một Đám tiệc, và xuất Đám tiệc ra Excel,
So that tôi đưa danh sách khách mời có sẵn vào app trong vài phút và gửi được bản tổng kết cho người nhà.

**Acceptance Criteria:**

**Given** S49 › ⋮ › "Tải file mẫu" (hoặc S48 › ⋮)
**When** tải
**Then** nhận file `.xlsx` dựng trên máy bằng bộ ghi `.xlsx` sẵn có (Story 5.1, 9.1), tên cột theo Ngôn ngữ giao diện, có nhận diện phiên bản mẫu: sheet **Hướng dẫn**; sheet **Khách mời** (Họ tên*, Quan hệ, Tiền mừng, Số người đi cùng, Có đến, Hình thức nhận, Quà hiện vật, Ghi chú); sheet **Chi phí** (Ngày*, Nội dung*, Danh mục, Danh mục con, Số tiền*, Tài khoản tiền*, Ghi chú); ô Quan hệ, Có đến, Hình thức nhận, Danh mục, Tài khoản tiền có danh sách chọn (`dataValidation` trỏ sheet danh sách ẩn) lấy từ Hộ lúc tải, chỉ gồm Danh mục Chi chưa ẩn và Tài khoản tiền người tải được dùng (FR-65, FR-13, AD-15, AD-30, UX-DR501)
**And** tải file mẫu chạy được khi mất mạng; `test/fixtures/events/` có file mẫu đã điền (dữ liệu giả) cho bộ test

**Given** chọn một file đã điền ở S49 › ⋮ › "Nhập từ Excel"
**When** app đọc trên máy (không gửi file lên máy chủ) bằng `xlsx_reader` sẵn có
**Then** xem trước hai phần **Khách mời** và **Chi phí** như S35: số dòng hợp lệ, từng dòng lỗi kèm lý do (thiếu họ tên, Tiền mừng hoặc Số tiền không đọc được, Số người đi cùng ngoài 0–99, ngày sai, Tài khoản tiền không có hoặc người nhập không được dùng, Có đến không thuộc danh sách), quan hệ mới sẽ thêm, Danh mục và Tài khoản tiền chưa khớp được ánh xạ (chọn cái có sẵn; Chủ hộ tạo mới được như Story 9.1); không ghi gì tới khi xác nhận; file sai định dạng báo "File không đúng định dạng Excel Đám tiệc" kèm tải file mẫu (FR-65, UX-DR501, UX-DR267)
**And** số tiền đọc bằng số thập phân, không qua `double`; ô Tiền mừng trống là 0; dòng hoàn toàn trống bị bỏ qua

**Given** xác nhận nhập và có mạng
**When** ghi
**Then** mỗi dòng có ID UUID v5 `(hid, "event:" + event_id + ":guests" hoặc ":costs", dấu vân tay dòng)`, chỉ-cho-tạo, mang `import_batch_id`; dòng Khách mời thành `event_guests`, dòng Chi phí thành khoản Chi có `event_id` (nguồn là Quỹ riêng của chính người nhập thì ghi vào vùng riêng); ghi qua `LedgerWriter` theo giới hạn tra cứu Rules, có tiến độ; nhập lại cùng file không tạo trùng và xem trước báo số dòng trùng sẽ bỏ qua (FR-65, AD-7, AD-25, AD-30)
**And** mất mạng: nút Nhập tắt kèm "Cần mạng để nhập file"; mất mạng giữa chừng thì báo đúng tình trạng và "Thử lại" chạy tiếp không trùng (AD-25)

**Given** màn kết thúc của một lần nhập, hoặc danh sách lần nhập của Đám tiệc
**When** chọn "Hoàn tác lần nhập này" và xác nhận (nêu số Khách mời và khoản Chi bị xoá)
**Then** mọi bản ghi mang `import_batch_id` đó bị xoá mềm qua `LedgerWriter` bằng bộ máy của Story 9.4; cần mạng; nhập lại sau khi hoàn tác tạo lại bình thường (AD-12, AD-25)

**Given** S49 › ⋮ › "Xuất Excel" (mọi Vai trò)
**When** xuất
**Then** file `<tên Đám tiệc>.xlsx` dựng trên máy, chạy offline, gồm sheet **Tổng kết** (thông tin Đám tiệc và các số của `eventTotals`), **Khách mời**, **Chi phí** cùng cột với file mẫu (nhập lại được qua chính luồng này); chỉ chứa Giao dịch người xuất thấy (FR-13, FR-65, AD-15)
**And** test round-trip: xuất → nhập vào một Đám tiệc trống → cùng Khách mời và khoản Chi

**Given** Người xem hoặc Người ghi tạm khoá
**When** mở menu ⋮ của S49
**Then** chỉ có "Xuất Excel" và "Tải file mẫu"; không có "Nhập từ Excel" (FR-5)

**Given** `integration_test` (UJ-7)
**When** chạy trên Emulator
**Then** luồng: tạo Đám tiệc → nhập file mẫu đã điền (thấy dòng lỗi, rồi file đúng) → S49 tab Khách mời có đủ dòng → Thêm nhanh một Khách mời → ghi một khoản Chi từ S11 → Tổng quan có Thu, Chi, Tổng và biểu đồ → hoàn tác lần nhập → xuất Excel; có `takeScreenshot` ở xem trước nhập, Tổng quan, sau hoàn tác

## Epic 16: Vàng và giá thị trường — Tài khoản vàng, giá quy đổi, giá vàng và tỷ giá tự động

Gia đình lập Tài khoản vàng giữ số vàng theo chỉ, lượng hay gram, đặt giá quy đổi cho mỗi Loại vàng và luôn thấy số vàng đó đáng bao nhiêu tiền; mua, bán, nhận và mừng vàng ghi như mọi Giao dịch. App lấy giá vàng và tỷ giá từ nguồn công khai để gợi ý; Chủ hộ áp dụng một chạm hoặc bật tự áp dụng; Giao dịch cũ không bao giờ đổi. Vàng mừng ở Đám tiệc vào thẳng Tài khoản vàng. Yêu cầu của chủ sản phẩm, 08/12/2026 (sprint-change-proposal-2026-12-08-gold-prices.md). Chỉ có ở OurMoney, không theo Money Manager (phần tỷ giá giữ FR-11). Chạy sau Epic 15; chỉ Story 16.5 cần Epic 15, Story 16.1–16.4 không phụ thuộc Epic 15.

**Quyết định của Vuong (08/12/2026), nguyên văn:** "Cho phép chỉ ghi chú hoặc tính chung vào tài khoản loại vàng, cho phép người dùng lập tài khoản vàng và config giá trị quy đổi cho khoản vàng đó ra tiền, nó sẽ tính là khoản riêng và cho phép người dùng xem giá trị quy đổi của số vàng đó sang tiền. Cân nhắc cho đọc API từ nguồn khác để cập nhật lại giá vàng trong App cũng như giá quy đổi giữa các loại tiền tệ."

**Quyết định của Vuong cho Q-GOLD-1…4 (Vuong xác nhận 08/12):** (1) Nguồn giá: tỷ giá Vietcombank, ExchangeRate-API dự phòng; giá vàng SJC + một nơi bán dự phòng, mỗi nguồn chỉ bật sau khi kiểm điều khoản hoặc xin được phép; nhập tay luôn dùng được. (2) Định giá vàng theo giá mua vào. (3) Biểu đồ tài sản ròng định giá vàng theo giá hôm nay ở mọi điểm, không lưu lịch sử giá. (4) **Có Quỹ riêng bằng vàng** (đổi so với đề xuất "chỉ sổ chung"): Chủ hộ và Người ghi tạo Quỹ riêng bằng một Loại vàng bất kỳ của Hộ, định giá theo giá của Loại vàng đó, riêng tư theo FR-13 và AD-3 không đổi gì (Chủ hộ không ngoại lệ); Loại vàng của Hộ vẫn chỉ Chủ hộ tạo, sửa; bổ sung cùng ngày: mọi Thành viên tạo được Quỹ riêng thì tạo được **Loại vàng riêng** cho Quỹ của mình, nằm ở vùng riêng, chỉ người đó thấy (Story 16.1, 16.2). Cũng đã xác nhận: "khoản riêng" là một dòng tài sản riêng nhóm "Vàng"; Tự áp dụng mặc định tắt; mỗi giờ 07:00–22:00 với ngưỡng 24/72 giờ và 15%/5%; đơn vị nhỏ chỉ 0,01, lượng 0,001, gram 0,01, đơn vị không đổi sau khi tạo.

**FRs:** FR-66, FR-67, FR-68 (và phần mở rộng của FR-7, FR-8, FR-10, FR-11, FR-13, FR-31, FR-57, FR-64) · **NFR:** NFR riêng của vàng và giá thị trường (PRD §4.18), NFR-1, NFR-11 · **Kiến trúc:** AD-5, AD-6, AD-7, AD-10, AD-11, AD-12, AD-15, AD-20, AD-26, AD-30, AD-31 · **UX-DR:** UX-DR458–UX-DR463, UX-DR465; component `gold-account-row`, `quantity-input`, `price-freshness`, `price-update-banner`, `price-update-sheet`, `account-card`, `amount-input`, `collapsible-field`, `toggle-switch`, `checkbox`, `row-tag`

**Quy tắc chung của epic:** vàng là tiền tệ hàng hoá (mã `XAU-<CHI|LUONG|GRAM>-<UUID v7>`, AD-31), số lượng là `Money` số nguyên, không `double`, không trường số lượng riêng; mọi đổi đơn vị và quy đổi chỉ trong `domain/money/`; mọi lần ghi sổ đi qua `LedgerWriter`; tỷ giá hiện hành của Hộ chỉ đổi bằng thao tác của Chủ hộ (AD-10); app không gọi nguồn giá bên ngoài; test của Functions dùng file mẫu và `fetch` giả, không bao giờ gọi nguồn thật; Analytics, log, báo lỗi không mang số lượng vàng, giá trị hay tên Loại vàng; mỗi màn có bố cục compact và expanded; mỗi story có unit test, widget test, golden (Windows; Linux ở bước QA của epic) cho component mới, và bước `integration_test` với `takeScreenshot` ở các bước đáng xem. **Giao diện (Calm Layers, Sprint Change Proposal 11/12/2026):** epic chạy sau Epic 19; màn mới dùng widget của Story 19.2 — nhóm nội dung là `GroupedList` (tiêu đề nhóm ngoài thẻ, hàng trong thẻ trắng), nút phụ `TonalButton`, hành động xoá trong `DangerZone` bằng `DangerTonalButton`, bộ chọn chế độ `SegmentedControl`, ô nhập lõm; không `OutlinedButton`, không token màu mới (DESIGN Quy tắc Calm Layers, UX-DR486–UX-DR491).

### Story 16.1: Vàng là một tiền tệ: Loại vàng, mã vàng và định giá trong lõi

As a Chủ hộ,
I want vàng được ghi như một tiền tệ có đơn vị chỉ, lượng hoặc gram,
So that mua, bán, nhận vàng và báo cáo dùng đúng bộ máy tiền của sổ mà không sai một ly nào.

**Acceptance Criteria:**

**Given** `lib/domain/money/`
**When** dùng mã tiền tệ
**Then** có kiểu đọc mã nhận mã ISO 4217 và mã vàng `XAU-<CHI|LUONG|GRAM>-<UUID v7>` (sai dạng trả `Failure` dữ liệu không hợp lệ); `minorDigitsOf` trả CHI 2, LUONG 3, GRAM 2 (VND 0, mã ISO khác 2 như cũ); hàm đổi số lượng giữa chỉ, lượng, gram (1 lượng = 10 chỉ = 37,5 g) chỉ để hiển thị, làm tròn half-even theo số chữ số của đơn vị đích (FR-66, AD-10, AD-31)
**And** unit test: 1,25 lượng = 12,5 chỉ = 46,88 g; 0,01 chỉ (1 ly) giữ đúng; mã vàng sai đơn vị hay sai UUID bị từ chối; `Money` vàng không bao giờ đi qua `double`

**Given** `households/{hid}/currencies/{code}`
**When** Chủ hộ tạo một Loại vàng của Hộ (tên ≤ 40, đơn vị, `price_key?`, giá quy đổi cho 1 đơn vị)
**Then** app sinh mã `XAU-<UNIT>-<UUID v7>` và ghi document với `kind: gold`, `label`, `unit`, `price_key`, `fx_to_main` (chuỗi thập phân, chuẩn hoá như `normalizeRateInput`), `rate_source: manual`; entity freezed `GoldType` đọc được qua repository tiền tệ sẵn có (Story 7.8), chạy offline; sửa được tên, `price_key`, giá; mã, `kind`, `unit` không đổi (FR-66, FR-67, AD-31)

**Given** `firestore.rules`
**When** chạy `test/rules/` trên Emulator
**Then** có test cho: Chủ hộ tạo, sửa Loại vàng của Hộ đúng trường; Người ghi, Người xem, người ngoài Hộ tạo, sửa Loại vàng của Hộ bị từ chối; `unit` không khớp mã, đổi `kind`/`unit`, `label` quá 40, giá không phải chuỗi thập phân dương, trường lạ bị từ chối; xoá bị từ chối; `isCurrency` của `transactions`, `accounts`, `templates`, `recurring_rules`, `installment_plans` ở cả hai vùng nhận mã vàng đúng dạng và từ chối mã vàng sai dạng; ở sổ chung mã vàng phải là Loại vàng của Hộ (mã của Loại vàng riêng hay mã chưa có bị từ chối) `[ASSUMPTION: thêm một lần đọc exists]`; `accounts` ở vùng riêng nhận mã vàng chỉ với `type: fund` (Quỹ riêng bằng vàng, Vuong xác nhận 08/12, Q-GOLD-4), `type: gold` ở vùng riêng bị từ chối; Rules của Loại vàng riêng và vùng riêng có test ở Story 16.2; Tiền tệ phụ ISO cũ vẫn ghi được như Story 7.8 (AD-6, AD-31)

**Given** `households/{hid}/private/{membership_id}/currencies/{code}` (Loại vàng riêng)
**When** một Thành viên được tạo Quỹ riêng (Chủ hộ, Người ghi không tạm khoá) tạo Loại vàng riêng cho Quỹ của mình
**Then** app sinh mã cùng dạng `XAU-<UNIT>-<UUID v7>`; use case ghi qua `LedgerWriter`, và chỉ `LedgerWriter` chọn vùng riêng của người đang đăng nhập (cùng trường, cùng chuẩn hoá giá như Loại vàng của Hộ), chạy offline; `GoldType` mang `visibility: shared | private(membershipId)`; hàm tra mã vàng trong `domain/money/` tìm Loại vàng của Hộ rồi Loại vàng riêng của người đang đăng nhập; `effectiveRate` của Loại vàng riêng luôn trả giá trong document (Tự áp dụng của Hộ không áp) `[ASSUMPTION]`; contract test trên `memory/` và Emulator kiểm vùng ghi và việc tra mã (Vuong xác nhận 08/12; FR-66, FR-67, AD-3, AD-4, AD-20, AD-31)

**Given** một Tài khoản tiền có `currency` là mã vàng (Tài khoản vàng `type: gold` ở sổ chung, hoặc Quỹ riêng bằng vàng `type: fund` ở vùng riêng)
**When** tính Số dư và giá trị
**Then** Số dư là số lượng vàng tính từ Giao dịch như mọi Tài khoản tiền (FR-7); hàm thuần định giá trả giá trị quy đổi = Số dư × tỷ giá hiện hành của Loại vàng (ở story này là giá trong document; Story 16.4 thay bằng `effectiveRate`), dùng cho tổng nhóm, tổng tài sản, tài sản ròng và biểu đồ tài sản ròng; biểu đồ tài sản ròng dùng giá hôm nay cho mọi điểm, không lưu lịch sử giá (Vuong xác nhận 08/12, Q-GOLD-3); Quỹ riêng bằng vàng chỉ vào tổng của chủ Quỹ theo `ledgerVisibility` như mọi Quỹ riêng; Tài khoản tiền bằng Tiền tệ phụ vẫn quy đổi theo tỷ giá đã lưu của từng Giao dịch (FR-10, FR-11, FR-13, FR-67, AD-11, AD-31)
**And** unit test: đổi giá quy đổi làm đổi giá trị Tài khoản vàng nhưng không đổi tổng Thu/Chi của báo cáo hay Ngân sách; "Tính vào tổng" tắt thì không cộng; Tài khoản vàng đã ẩn, đã xoá xử lý như mọi Tài khoản tiền

**Given** `LedgerWriter`
**When** ghi Thu, Chi bằng mã vàng (kèm `fx_to_main`), Chuyển khoản tiền → vàng hoặc vàng → tiền (kèm `to_amount`, `to_fx_to_main`), điều chỉnh số dư vàng
**Then** ghi đúng như Giao dịch Tiền tệ phụ, kể cả khi mất mạng; báo cáo, tổng Sổ, Ngân sách quy đổi khoản vàng theo giá đã lưu trên Giao dịch; contract test trên `memory/` và Emulator "ghi Thu vàng offline → hiện ngay ở Sổ" (FR-11, FR-14, AD-8, AD-10, AD-20)

**Given** xuất và nhập file
**When** xuất Excel/CSV, JSON (Story 5.1, 5.2) hoặc nhập Excel theo mẫu (Story 9.1)
**Then** cột tiền tệ của dòng vàng ghi "<tên Loại vàng> (<đơn vị>)", số tiền là số lượng theo đơn vị đó; nhập lại khớp đúng chuỗi ấy (không phân biệt hoa thường) với Loại vàng của Hộ trước, rồi Loại vàng riêng của người nhập `[ASSUMPTION]`, không khớp → dòng lỗi "Không có Loại vàng này trong Hộ"; JSON có danh sách Loại vàng (của Hộ, và Loại vàng riêng của chính người xuất) và mã vàng trên Giao dịch, kèm `schema_version`; file của người khác không có Loại vàng riêng nào của người xuất; test round-trip một Hộ có Tài khoản vàng và một Quỹ có Loại vàng riêng (FR-13, FR-31, FR-57, AD-15, AD-31)

**Given** máy chủ MCP (Epic 14)
**When** gọi `list_accounts`, `list_transactions`, `propose_transaction`
**Then** Tài khoản vàng, và Quỹ riêng bằng vàng của chính kết nối, trả `currency` là mã vàng kèm `currency_label`, `unit` (Loại vàng riêng chỉ đọc từ vùng riêng của chính kết nối); Giao dịch vàng trả số lượng số nguyên kèm mã; `propose_*` với mã vàng bị từ chối với lỗi rõ ràng; test trên Emulator (AD-26, AD-31)

### Story 16.2: Tài khoản vàng: tạo, xem và ghi Giao dịch bằng vàng

As a Chủ hộ,
I want lập Tài khoản vàng, thấy ngay số vàng và giá trị quy đổi, và ghi mua, bán, nhận vàng,
So that cả nhà biết vàng đang ở đâu, bao nhiêu và đáng bao nhiêu tiền.

**Acceptance Criteria:**

**Given** Chủ hộ ở S25 chọn loại **Vàng**
**When** điền Tên, chọn Loại vàng (hoặc "Thêm Loại vàng…" mở S54: tên, đơn vị `SegmentedControl` Chỉ · Lượng (cây) · Gram, nguồn giá thị trường hoặc "Chỉ nhập tay", giá quy đổi cho 1 đơn vị), Số lượng ban đầu bằng `quantity-input`, Nhóm (mặc định "Vàng"), Tính vào tổng, rồi Lưu
**Then** Tài khoản vàng được ghi qua `LedgerWriter`, kể cả khi mất mạng; form không có trường tiền tệ, không có "Chuyển khoản tính như Chi"; S54 khoá đơn vị sau khi lưu kèm chú thích "Không đổi được đơn vị sau khi tạo" (FR-66, FR-67, UX-DR459, AD-31)
**And** Người ghi, Người xem không thấy "Thêm Loại vàng" và không tạo được Tài khoản vàng (FR-5); Người ghi vẫn tạo được Quỹ riêng bằng vàng cho chính mình (xem dưới)

**Given** tab Tài khoản (S24, đoạn Tài khoản tiền) và Home › Số dư (nhóm thu gọn mặc định, Story 4.15)
**When** Hộ có Tài khoản vàng
**Then** mỗi Tài khoản vàng là `gold-account-row` trong nhóm "Vàng": tên, Loại vàng, số lượng "12,5 chỉ", dòng phụ "≈ 106.500.000 ₫"; tổng nhóm và tổng tài sản cộng giá trị quy đổi; trình đọc màn hình đọc tên, số lượng kèm đơn vị và giá trị (FR-66, FR-67, UX-DR463)

**Given** chạm một Tài khoản vàng
**When** S52 mở
**Then** đầu màn có số lượng lớn, "≈ giá trị", dòng quy đổi đơn vị ("= 1,25 lượng = 46,88 g"), `price-freshness` (giá quy đổi, giờ đặt hoặc áp dụng, nguồn); phần Ngày/Tháng/Năm như S26 theo số lượng; menu ⋮: Sửa, Điều chỉnh số dư (nhập số lượng thực tế), Mua vàng, Bán vàng (FR-66, FR-67, FR-8, UX-DR458)

**Given** S11 tab Thu hoặc Chi với Tài khoản tiền là Tài khoản vàng
**When** nhập số lượng
**Then** ô số tiền thành `quantity-input` (hậu tố đơn vị, dấu thập phân theo Ngôn ngữ giao diện, không phím `000`, tối đa số chữ số của đơn vị), dòng phụ "≈ X ₫"; trường điều kiện **Giá quy đổi** điền sẵn giá hiện hành, sửa được cho riêng Giao dịch; Lưu ghi `fx_to_main` đã chọn (FR-66, FR-67, UX-DR462)

**Given** S52 › ⋮ › "Mua vàng" (hoặc tab Chuyển khoản với Đích là Tài khoản vàng)
**When** nhập số tiền trả và số lượng nhận (hoặc giá)
**Then** form là Chuyển khoản khác tiền tệ (HV-4) với ba ô số tiền · giá cho 1 đơn vị · số lượng, nhãn "Giá" thay "Tỷ giá", ô vừa tính lại có nhãn "đã tính lại"; Lưu ghi một Chuyển khoản nội bộ; "Bán vàng" là chiều ngược lại; phí theo tiền tệ nguồn (FR-11, FR-14, FR-66, UX-DR462)

**Given** Giao dịch vàng trong Sổ, S12, S14, Báo cáo
**When** hiện
**Then** dòng ghi số lượng kèm đơn vị và tên Loại vàng ("+2 chỉ SJC miếng") với dòng phụ "≈ 17.040.000 ₫" theo giá đã lưu; tổng ngày, Kỳ, Báo cáo cộng giá trị theo giá đã lưu (FR-25, FR-67)

**Given** S23 Cài đặt Hộ
**When** mở mục **Tiền tệ và vàng** (thay "Tiền tệ phụ")
**Then** có hai nhóm `GroupedList` "Tiền tệ phụ" và "Loại vàng", mỗi hàng tên và giá hiện hành; Chủ hộ có `TonalButton` "+ Thêm Tiền tệ phụ", "+ Thêm Loại vàng" trong thẻ của nhóm; chạm một Loại vàng mở S54 để sửa tên, nguồn, giá (FR-11, FR-67, UX-DR459)

**Given** Chủ hộ hoặc Người ghi ở S25 loại Quỹ › Riêng (HV-19)
**When** chọn tiền tệ là một Loại vàng (nhóm "Loại vàng" dưới các tiền tệ: Loại vàng của Hộ, Loại vàng riêng của mình), nhập số lượng ban đầu bằng `quantity-input`, rồi Lưu
**Then** use case gọi `LedgerWriter`, và **chỉ `LedgerWriter`** chọn vùng: Quỹ được ghi vào `households/{hid}/private/{membership_id}/accounts` với `type: fund`, `currency` là mã vàng, kể cả khi mất mạng; màn hình không tự ghép đường dẫn, không có công tắc "Quỹ nhận mặc định" `[ASSUMPTION: Quỹ riêng bằng vàng không làm Quỹ nhận mặc định]`; contract test trên `memory/` và Emulator kiểm vùng và các trường (FR-13, FR-66, AD-3, AD-4, AD-20, AD-31, UX-DR459) [Vuong xác nhận 08/12, Q-GOLD-4]
**And** nhóm "Loại vàng" luôn có dòng cuối "Tạo Loại vàng riêng…" — kể cả khi Hộ chưa có Loại vàng nào — mở S54 biến thể "Loại vàng riêng" (tên, đơn vị khoá sau khi lưu, nguồn giá hoặc "Chỉ nhập tay", giá quy đổi; chú thích khoá "Chỉ bạn thấy Loại vàng này. Người khác, kể cả Chủ hộ, không thấy tên, giá hay số lượng." `[ASSUMPTION câu chữ]`); Lưu ghi Loại vàng riêng qua `LedgerWriter` vào `private/{membership_id}/currencies` (Story 16.1) rồi quay về S25 với Loại vàng đó đã chọn; Loại vàng riêng không hiện ở S23, ở S51, ở bộ chọn của người khác `[ASSUMPTION: không ở S23]`; Người xem, Người ghi tạm khoá không tạo được Quỹ nào hay Loại vàng riêng nào (FR-5) [Vuong xác nhận 08/12: mọi Thành viên tạo được Loại vàng cho Quỹ riêng của mình]

**Given** chủ Quỹ riêng bằng vàng
**When** xem S29, S24, Home › Số dư, bộ chọn S11, chi tiết Quỹ
**Then** Quỹ là `gold-account-row` kèm `private-fund-badge` biến thể chủ Quỹ: tên, Loại vàng, số lượng "3 chỉ", "≈ 25.560.000 ₫" theo giá quy đổi hiện hành hiệu lực của Loại vàng; tổng nhóm, tổng tài sản, tài sản ròng và biểu đồ tài sản ròng **của chủ Quỹ** cộng giá trị đó; chi tiết Quỹ dùng đầu màn S52 với `price-freshness` chỉ đọc (không "Áp dụng", kể cả khi chủ Quỹ là Chủ hộ); ⋮ Sửa, Điều chỉnh số dư (số lượng), Mua vàng, Bán vàng; Thu/Chi vàng ở S11 như Tài khoản vàng (`quantity-input`, Giá quy đổi) ghi vào vùng riêng qua `LedgerWriter` (FR-13, FR-66, FR-67, UX-DR458, UX-DR462, UX-DR463)
**And** Mua vàng từ một Tài khoản tiền ở sổ chung, hay chuyển vàng từ Tài khoản vàng, vào Quỹ riêng bằng vàng của chính mình (Loại vàng của Hộ hay Loại vàng riêng): `LedgerWriter` ghi Chuyển khoản ở sổ chung với tiền tệ phía nguồn và Đích là bí danh `pf:{membership_id}` (không bao giờ ID thật của Quỹ) và `transfer_side` cùng batch ở vùng riêng; mã vàng phía đích, `to_amount`, `to_fx_to_main` chỉ nằm trong `transfer_side`; contract test kiểm document ở sổ chung chỉ mang bí danh `pf:`, không có ID, tên, số lượng đích của Quỹ, và **không có mã hay tên của Loại vàng riêng** ở bất kỳ trường nào (kể cả Lịch sử sửa) (AD-3, AD-4, AD-20, AD-31)
**And** Quỹ có Loại vàng riêng: bộ chọn Đích của Chuyển khoản ra chỉ có Quỹ riêng khác của chính mình (Chuyển khoản nằm hẳn trong vùng riêng); `LedgerWriter` từ chối Chuyển khoản ở sổ chung có Nguồn là Quỹ đó; Bán vàng từ Quỹ đó vào Quỹ riêng bằng tiền của mình ghi được `[ASSUMPTION]`; có unit test cho use case và contract test

**Given** một Thành viên khác, kể cả Chủ hộ, trong Hộ có Quỹ riêng bằng vàng của Lan
**When** xem S29, S24, Home, tổng tài sản, tài sản ròng, biểu đồ tài sản ròng, Báo cáo theo Quỹ, Sổ, tìm kiếm, file xuất, MCP `list_accounts`
**Then** không có dòng, tên, Loại vàng, số lượng hay giá trị nào của Quỹ đó; tổng không gồm nó; Chuyển khoản vào/ra hiện "Quỹ riêng của Lan" như mọi Quỹ riêng; Chủ hộ đổi giá Loại vàng đó chỉ đổi giá trị trên máy của Lan; unit test hàm tài sản ròng với hai người xem (chủ Quỹ có, người khác không) và widget test S24 với Chủ hộ (FR-10, FR-13, FR-67, AD-3, AD-11)

**Given** `firestore.rules`
**When** chạy `test/rules/` trên Emulator
**Then** có test: chủ vùng (`active`) tạo, sửa, đọc Quỹ `type: fund` mang mã vàng ở `private/{membership_id}/accounts` và Thu/Chi mã vàng trong vùng đó; chủ vùng (`active`, Chủ hộ hay Người ghi) tạo, sửa, đọc Loại vàng riêng ở `private/{membership_id}/currencies/{code}` đúng trường; Chủ hộ, Thành viên khác, người ngoài Hộ, membership đã kết thúc đọc hay ghi Quỹ đó hay Loại vàng riêng đó bị từ chối (không ngoại lệ cho Chủ hộ); Loại vàng riêng: mã sai dạng, mã ISO, `unit` không khớp mã, đổi `kind`/`unit`, `label` quá 40, giá không phải chuỗi thập phân dương, trường lạ, xoá bị từ chối; `type: gold` ở vùng riêng bị từ chối; `members/{uid}.private_receiving_currency` là mã vàng bị từ chối; Chuyển khoản sổ chung tới Quỹ riêng bằng vàng chỉ nhận bí danh `pf:{…}`; Giao dịch, Mẫu ở sổ chung mang mã của Loại vàng riêng bị từ chối (AD-3, AD-4, AD-6, AD-31)

**Given** `integration_test` trên Emulator (web; Android theo chính sách AGENTS.md)
**When** chạy
**Then** luồng: Chủ hộ có Loại vàng "SJC miếng" → Người ghi Lan tạo Quỹ riêng bằng vàng "Vàng của Lan" 3 chỉ SJC miếng → Lan thấy hàng và giá trị ở S24, tài sản ròng tăng → Lan tạo Quỹ riêng thứ hai với "Tạo Loại vàng riêng…" ("Nhẫn cưới", gram) → đăng nhập Chủ hộ: không có hai hàng đó, S23 không có "Nhẫn cưới", tài sản ròng không đổi; có `takeScreenshot` ở S25 chọn Loại vàng, S54 biến thể riêng, S24 của Lan, S24 của Chủ hộ

**Given** trình đọc màn hình, cỡ chữ 200%, 360 px
**When** dùng S24, S25, S52, S54 và S11 với vàng
**Then** số lượng đọc kèm đơn vị đủ chữ, không cắt chữ, vùng chạm ≥ 48 (NFR-11)

**Given** golden test và `integration_test` trên Emulator (web; Android theo chính sách AGENTS.md)
**When** chạy
**Then** golden cho `gold-account-row`, `quantity-input`, đầu S52 ở sáng, tối, 100% và 200%; luồng: S25 loại Vàng → S54 tạo "SJC miếng" (chỉ) → số lượng ban đầu 10 chỉ → S24 thấy hàng vàng → Mua vàng 2 chỉ từ Tiền mặt → S52 thấy 12 chỉ và giá trị → Thu 0,5 chỉ; có `takeScreenshot` ở S54, S24, S52, form Mua vàng

### Story 16.3: Hàm lấy giá vàng và tỷ giá theo lịch, ảnh chụp giá dùng chung

As a Thành viên,
I want app có sẵn giá vàng và tỷ giá mới lấy từ nguồn công khai,
So that tôi không phải tự tra giá rồi gõ tay.

**Acceptance Criteria:**

**Given** bộ nguồn đã chốt (Q-GOLD-1)
**When** bắt đầu story
**Then** spec ghi nguồn cho giá vàng (bảng giá công khai của SJC, và tên nơi bán thứ hai làm dự phòng) và tỷ giá (bảng tỷ giá công khai của Vietcombank, ExchangeRate-API bản miễn phí làm dự phòng), kết quả kiểm điều khoản sử dụng của từng nguồn, yêu cầu ghi công, và nguồn nào cần khoá API; nguồn chưa rõ điều khoản chỉ được bật trên `dev`; bật trên `prod` là việc "Ask Vuong" (PRD §7, AGENTS.md). Bộ nguồn đã chốt (Vuong xác nhận 08/12, Q-GOLD-1): tỷ giá Vietcombank + ExchangeRate-API dự phòng, giá vàng SJC + một nơi bán dự phòng; giá nhập tay luôn dùng được khi chưa có nguồn nào bật

**Given** `functions/src/market-prices/`
**When** dựng hàm
**Then** có scheduled function v2 `refreshMarketPrices` ở `asia-southeast1`, chạy mỗi 60 phút từ 07:00 đến 22:00 giờ Việt Nam; mỗi nguồn là một adapter gồm phần tải (`fetch` có sẵn của Node 24, timeout 10 giây, User-Agent chung) và hàm `parse` thuần trả danh sách giá (`price_key` hoặc mã ISO, giá mua/bán VND cho 1 chỉ hoặc VND cho 1 đơn vị ngoại tệ, giờ của nguồn); khoá API (nếu có) đọc từ Secret Manager; hàm không đọc dữ liệu Hộ nào (FR-68, AD-5, AD-31)
**And** hàm ghi `market_prices/latest` đúng hình dạng của AD-31 (`schema_version`, `updated_at`, `gold.{price_key}`, `fx.{ISO}`, `sources.{id}`), giá là chuỗi thập phân

**Given** kết quả của một lần chạy
**When** một nguồn lỗi (HTTP lỗi, timeout, định dạng đổi), trả số không hợp lệ (không dương, `sell < buy`) hoặc giá lệch quá 15% (vàng) / 5% (tỷ giá) so với giá đã nhận
**Then** nguồn lỗi giữ giá tốt gần nhất kèm `fetched_at` cũ và tăng `consecutive_failures`; số không hợp lệ bị bỏ; giá lệch nhiều chỉ được nhận ở lần chạy liền sau nếu cùng giá; nguồn khác không bị ảnh hưởng (FR-68, AD-31; ngưỡng lệch Vuong xác nhận 08/12)
**And** `config/app.market_prices_enabled = false` → hàm thoát ngay, không ghi gì

**Given** bộ test của `functions/`
**When** chạy `npm --prefix functions test` trên Firestore Emulator
**Then** mỗi `parse` có test với file mẫu đã ghi lại trong `functions/test/fixtures/market-prices/` (kể cả file sai định dạng); handler có test với `fetch` giả cho: mọi nguồn tốt, một nguồn lỗi, timeout, giá lệch bị giữ rồi được nhận ở lần sau, `sell < buy`, công tắc tắt; **không test nào gọi mạng thật** (AGENTS.md, AD-31)

**Given** `firestore.rules`
**When** chạy `test/rules/`
**Then** `market_prices/latest` đọc được khi đã đăng nhập, không đọc được khi chưa đăng nhập; mọi lần ghi từ client bị từ chối (AD-6, AD-31)

**Given** quan sát vận hành
**When** hàm chạy
**Then** mỗi lần chạy một log có cấu trúc (nguồn, số giá nhận, lỗi, thời gian), không ghi `audit_log`; có cảnh báo Cloud Monitoring khi một nguồn lỗi 6 lần liền hoặc `updated_at` cũ hơn 24 giờ; deploy lên `dev` rồi báo lại (AD-17, AD-31)

**Given** app
**When** đăng nhập
**Then** `data/firestore/` có `MarketPricesRepository` nghe `market_prices/latest` bằng một listener (ngoài `LedgerStore`), trả entity `MarketSnapshot` trong `domain/money/`; mất mạng trả bản trong cache; chưa từng có ảnh chụp trả rỗng; contract test trên `memory/` và Emulator (AD-14, AD-31)

### Story 16.4: Áp dụng giá mới cho vàng và tỷ giá: gợi ý, Áp dụng, Tự áp dụng

As a Chủ hộ,
I want thấy giá vàng và tỷ giá mới kèm giờ cập nhật và áp dụng bằng một chạm, hoặc để app tự áp dụng,
So that giá trị vàng và tỷ giá khi ghi luôn sát giá thật mà Giao dịch cũ không bị đổi.

**Acceptance Criteria:**

**Given** `lib/domain/money/`
**When** dùng `marketRateToMain` và `effectiveRate`
**Then** `marketRateToMain` đổi giá thị trường thành `fx_to_main` của một mã: vàng đổi từ giá mua vào cho 1 chỉ sang đơn vị của Loại vàng; Tiền chính VND dùng thẳng; Tiền chính khác VND quy qua tỷ giá hiện hành của VND trong Hộ (không có VND → không gợi ý cho vàng); tỷ giá chéo suy từ hai giá VND; làm tròn half-even tới 10 chữ số; `effectiveRate(doc, quote, now)` trả giá của ảnh chụp khi tự áp dụng bật, giá còn hạn (≤ 72 giờ) và `fetched_at` muộn hơn lần đổi cuối của document, ngược lại trả giá của document (FR-67, FR-68, AD-10, AD-31; giá mua vào Vuong xác nhận 08/12, Q-GOLD-2)
**And** unit test cho từng nhánh, kể cả Chủ hộ nhập tay sau khi có ảnh chụp (giá nhập tay thắng tới ảnh chụp mới hơn) và giá 23 giờ, 25 giờ, 73 giờ tuổi

**Given** giá thị trường khác giá hiện hành của một Loại vàng hay Tiền tệ phụ
**When** Chủ hộ mở S52, S23 › Tiền tệ và vàng, hoặc S24
**Then** S52 có `price-update-banner` "Giá mới 8.600.000 ₫/chỉ · cập nhật 10:15 08/12" + "Áp dụng"; S23 hiện `price-freshness` trên từng hàng và `TonalButton` "Cập nhật giá" cuối thẻ "Loại vàng"; S24 (tab Tài khoản) có dải dưới hàng tài sản ròng "Có giá mới cho N mục · cập nhật …" + "Xem" + "Để sau" (ẩn tới ảnh chụp mới hơn); Vai trò khác chỉ thấy dòng thông tin, không có nút (FR-68, UX-DR460, UX-DR461) [ASSUMPTION — UX-Q31]
**And** Quỹ riêng bằng vàng có Loại vàng riêng gắn `price_key`: chỉ chủ Quỹ thấy `price-update-banner` "Giá mới … · cập nhật …" + "Áp dụng" ở chi tiết Quỹ; Áp dụng ghi `fx_to_main`, `rate_source: market`, `rate_source_at` vào `private/{membership_id}/currencies/{code}` qua `LedgerWriter`, chạy offline; Loại vàng riêng không có ở S53, dải S24 của Chủ hộ hay Tự áp dụng của Hộ `[ASSUMPTION: Loại vàng riêng chỉ áp giá bằng tay]`; unit test và Rules test cho các trường này (FR-68, AD-31)

**Given** Chủ hộ mở S53 "Cập nhật giá"
**When** chọn các hàng và chạm "Áp dụng N giá" (hoặc "Áp dụng" trên một dải)
**Then** app ghi `fx_to_main`, `rate_source: market`, `rate_source_at` vào `currencies/{code}` qua repository của Story 7.8, chạy offline (chờ đồng bộ có `pending-pill`); snackbar "Đã cập nhật N giá. Giao dịch cũ không đổi."; hàng không có giá thị trường hoặc giá cũ hơn 72 giờ không chọn được, có dòng lý do; Rules có test cho `rate_source`, `rate_source_at` (FR-11, FR-68, AD-10, AD-31, UX-DR460)
**And** unit test: sau khi áp giá, `fx_to_main` của mọi Giao dịch đã có không đổi và tổng báo cáo cũ không đổi; giá trị Tài khoản vàng đổi theo giá mới

**Given** S53, công tắc "Tự áp dụng giá thị trường" (Chủ hộ)
**When** bật
**Then** app ghi `settings/currency.auto_apply_market_prices = true` (Rules: chỉ Chủ hộ, bool, có test); từ đó mọi chỗ điền sẵn tỷ giá hay giá quy đổi (S11 Thu/Chi, Chuyển khoản, số dư ban đầu) và định giá Tài khoản vàng, Quỹ riêng bằng vàng dùng `effectiveRate`, không máy nào ghi `currencies`; S23 ghi "Tự áp dụng · giá 10:15 08/12"; dải giá mới không hiện; tắt thì về giá trong document (FR-68, AD-10, AD-31)

**Given** Người ghi ghi Thu/Chi bằng Tiền tệ phụ hoặc vàng khi giá thị trường khác giá hiện hành
**When** mở trường Tỷ giá / Giá quy đổi ở S11
**Then** có `input-chip` "Dùng giá thị trường 8.600.000 ₫" đặt giá cho riêng Giao dịch đó; không đổi giá hiện hành của Hộ (FR-11, FR-68, UX-DR462)

**Given** ảnh chụp giá cũ hơn 24 giờ, cũ hơn 72 giờ, hoặc chưa từng có
**When** xem bất kỳ chỗ hiện giá thị trường
**Then** > 24 giờ: thêm `row-tag` "Có thể đã cũ"; > 72 giờ: không còn "Áp dụng", không tự áp dụng; chưa từng có: không hiện gì về giá thị trường; mất mạng dùng bản trong cache cùng quy tắc (FR-68, UX-DR461)

**Given** trình đọc màn hình
**When** dải giá mới xuất hiện
**Then** dải là vùng thông báo lịch sự, không cướp tiêu điểm; `price-freshness` đọc đủ giá, đơn vị, giờ, nguồn (NFR-11)

**Given** golden test và `integration_test` trên Emulator với `market_prices/latest` được ghi sẵn bằng Admin SDK của Emulator
**When** chạy
**Then** golden cho `price-freshness` (mới, cũ), `price-update-banner`, `price-update-sheet`; luồng: Chủ hộ thấy dải trên S24 → S53 → Áp dụng 2 giá → S52 giá trị đổi → bật Tự áp dụng → ghi ảnh chụp mới hơn → giá trị đổi không cần chạm → Người ghi dùng giá thị trường cho một Giao dịch; có `takeScreenshot` ở S24 có dải, S53, S52 sau áp dụng

### Story 16.5: Vàng mừng ở Đám tiệc vào Tài khoản vàng

As a Chủ hộ hoặc Người ghi,
I want ghi Khách mời mừng vàng theo số lượng và đưa số vàng đó vào Tài khoản vàng,
So that vàng cưới nằm đúng trong sổ, tính vào Thu và Tổng của Đám tiệc, và đối chiếu được với danh sách.

**Acceptance Criteria:**

**Given** `EventGuest` và `event_guests` (Story 15.1)
**When** thêm vàng mừng
**Then** entity có `giftGold` là `Money?` mã vàng, số lượng > 0; DTO ghi `gift_gold_amount`, `gift_gold_currency` qua `LedgerWriter` (giữ trường lạ); Rules có test: số nguyên > 0, mã vàng đúng dạng, hai trường cùng có hoặc cùng không (FR-64, AD-30, AD-31)

**Given** Hộ có ít nhất một Loại vàng
**When** Chủ hộ hoặc Người ghi mở S51
**Then** S51 có thêm **Mừng vàng**: chọn Loại vàng + `quantity-input`; Thêm nhanh giữ Loại vàng vừa chọn; `guest-row` dòng 2 thêm "2 chỉ SJC miếng"; dải tóm tắt tab Khách mời thêm "Vàng: 5 chỉ SJC miếng" theo từng Loại vàng; Hộ chưa có Loại vàng thì không có trường này, chỉ có Quà hiện vật (Story 15.4); chỉ Loại vàng của Hộ được chọn, Loại vàng riêng không bao giờ ở `event_guests` (FR-64, UX-DR465)

**Given** hàm `eventTotals` (Story 15.1)
**When** Đám tiệc có vàng mừng trong danh sách và khoản Thu vàng gắn Đám tiệc
**Then** trả thêm vàng theo danh sách và vàng đã ghi sổ **theo số lượng, theo từng mã vàng**, và số chênh; Thu và Tổng (Thu − Chi) gồm khoản Thu vàng quy theo `fx_to_main` đã lưu; tổng Tiền mừng bằng tiền không gồm vàng; unit test cho hai Loại vàng, chênh dương, chênh âm, Thu vàng gắn Đám tiệc trong Quỹ riêng bằng vàng (tính với chủ Quỹ, không tính với người khác, chú thích "Không gồm Quỹ riêng của người khác") (FR-13, FR-64, FR-65, AD-11, AD-31)

**Given** S49 Tổng quan khi vàng theo danh sách khác vàng đã ghi sổ
**When** xem
**Then** có dòng đối chiếu "Vàng theo danh sách: 5 chỉ · Đã ghi vào Tài khoản vàng: 3 chỉ · Chênh 2 chỉ" + "Ghi phần vàng chênh vào sổ" (Chủ hộ, Người ghi) → S11 tab Thu, Tài khoản tiền là Tài khoản vàng của Loại vàng đó (chọn khi có nhiều; danh sách chọn có cả Quỹ riêng bằng vàng cùng Loại vàng của chính người ghi), số lượng chênh, Đám tiệc, Danh mục Thu đã dùng cho Tiền mừng của Đám tiệc, giá quy đổi hiện hành hiệu lực; không ghi gì khi chưa Lưu; Hộ chưa có Tài khoản vàng của Loại vàng đó → Chủ hộ có "Tạo Tài khoản vàng" (S25), Người ghi thấy "Nhờ Chủ hộ tạo Tài khoản vàng" (FR-64, FR-66, UX-DR465)

**Given** file Excel của Đám tiệc (Story 15.6)
**When** tải file mẫu, nhập, xuất
**Then** sheet Khách mời có thêm cột "Vàng (số lượng)" và "Loại vàng" (danh sách chọn từ Loại vàng của Hộ); nhập kiểm số lượng theo số chữ số của đơn vị và Loại vàng có trong Hộ (lỗi theo dòng); file mẫu phiên bản trước (không có hai cột này) vẫn nhập được nhờ nhận diện phiên bản; test round-trip có vàng (FR-65, AD-25, AD-31)

**Given** `integration_test` trên Emulator (UJ-7 có vàng)
**When** chạy
**Then** luồng: Hộ có Loại vàng "SJC miếng" và Tài khoản vàng → S51 thêm Khách mời mừng 2 chỉ → S49 thấy chênh 2 chỉ → "Ghi phần vàng chênh vào sổ" → Lưu → chênh về 0, Thu và Tổng tăng theo giá đã lưu, S52 thấy +2 chỉ có `event-chip`; có `takeScreenshot` ở S51 có vàng, S49 trước và sau

## Epic 17: Quảng cáo ở Gói Miễn phí

Hộ ở Gói Miễn phí trên app mobile thấy quảng cáo vừa phải ở đúng bốn chỗ đã chốt, không bao giờ trong luồng ghi; Premium bỏ hết quảng cáo; ai muốn có thể xem một video để Hộ nhận thêm Lượt AI. Quyết định của Vuong, 11/12/2026, từ mockup [free-plan-ads](ux-designs/ux-our-money-management-2026-11-24/mockups/free-plan-ads.html) (sprint-change-proposal-2026-12-11-ads.md). Chỉ có ở OurMoney, không theo Money Manager.

**Vì sao là epic mới:** epics.md chưa có epic P3 nào, kể cả epic Gói trả phí (FR-33, FR-34) hay Trợ lý AI (FR-37…FR-42). Quảng cáo không nằm vừa epic P1 nào, nên thành epic P3 đầu tiên. Số 15 và 16 để dành cho PR #73 (Đám tiệc, Vàng).

**Phụ thuộc và cổng bật trên `prod`:** mọi story xây sau công tắc `ads_enabled` (mặc định tắt) nên merge vào `main` an toàn ở P1–P2, khi port Gói (`HouseholdPlanReader`) còn luôn trả Miễn phí. Chỉ bật `ads_enabled` trên `prod` khi đủ: epic Gói trả phí (FR-33, FR-34; adapter Gói thật và màn Gói `/plan`), Thành viên trẻ em (FR-47, cờ `is_child`), `app-ads.txt` (FR-48), chính sách bảo mật có mục quảng cáo (CR-2), tài khoản AdMob và mã quảng cáo thật. Bật trên `prod` là việc "Ask Vuong". Story 17.5 cần thêm epic Trợ lý AI (bộ đếm Lượt AI, FR-40); trước đó `ads_rewarded_enabled` tắt.

**FRs:** FR-35, FR-36 (khoá `ads_*`), FR-40 (video có thưởng) · **CR:** CR-1, CR-2, CR-4, CR-8 · **Kiến trúc:** AD-1, AD-5, AD-6, AD-14, AD-15, AD-17, AD-23, AD-24, AD-28, AD-29, AD-32 · **UX-DR:** UX-DR466–UX-DR472; component `ad-label`, `ad-native-card`, `ad-banner-slot`, `ad-interstitial`, `ad-rewarded-offer`, `snackbar`

**Quy tắc chung của epic:** chỉ `lib/services/impl/ads/` import `google_mobile_ads` (AD-1, `tool/check_imports.dart` thêm luật này); mọi quyết định hiện hay không là hàm thuần trong `lib/domain/ads/` với đồng hồ tiêm vào; không test nào gọi AdMob thật: unit test và widget test dùng `FakeAdsService`, `integration_test` dùng `FakeAdsService` qua override provider trên Emulator; màn nhập liệu (S11, bàn phím số, bảng chọn Danh mục, mọi form) không bao giờ có quảng cáo; không bao giờ gửi số tiền, ghi chú, tên Tài khoản tiền, Danh mục, Quỹ, Hộ hay Thành viên cho mạng quảng cáo; Analytics chỉ mang `placement` và `reason`; mỗi màn có quảng cáo được kiểm ở compact và expanded; golden Windows ở story, Linux ở bước QA của epic.

### Story 17.1: Nền quảng cáo: AdsService, AdMob và cổng hiện quảng cáo

As a chủ sản phẩm (Vuong),
I want một lớp quảng cáo tách khỏi phần còn lại của app, bật tắt và chỉnh được từ xa, chỉ chạy khi Hộ ở Gói Miễn phí và người dùng đã đồng ý,
So that các story quảng cáo sau chỉ cần đặt khung, còn quy tắc riêng tư và Gói nằm một chỗ và test được.

**Acceptance Criteria:**

**Given** `lib/services/ads_service.dart`
**When** khai báo port
**Then** có interface `AdsService` đúng AD-32: `initialize`, `loadNative`, `loadBanner`, `buildView`, `preloadInterstitial`, `showInterstitial`, `showRewarded`, `dispose`; enum `AdPlacement` (`home_native`, `book_native`, `banner_reports`, `banner_accounts`, `banner_book_periods`, `interstitial_after_save`, `rewarded_ai_uses`); `AdLoadResult` và `AdShowResult` là sealed class Dart thuần; không kiểu nào của `google_mobile_ads` lọt ra ngoài `lib/services/impl/ads/` (AD-1, AD-32)
**And** `tool/check_imports.dart` báo lỗi khi file ngoài `lib/services/impl/` import `package:google_mobile_ads`; có test cho luật này

**Given** adapter `lib/services/impl/ads/admob_ads_service.dart`
**When** chạy trên app Android
**Then** thêm `google_mobile_ads` (kiểm phiên bản trên pub.dev lúc làm, spine §Stack ghi 9.3.0; cập nhật §Stack nếu khác); App ID AdMob vào `AndroidManifest.xml` qua `manifestPlaceholders` theo flavor; flavor `dev` luôn dùng App ID và mã quảng cáo thử của Google, `prod` dùng mã thật đặt trong cấu hình flavor (hằng lúc build, không bí mật, không ở Remote Config); SDK chỉ khởi tạo lười khi cổng (dưới đây) lần đầu cho phép; không khởi tạo ở bản web (AD-32)
**And** `NoAdsService` dùng cho bản web và khi cổng chặn: không khởi tạo SDK, mọi lần tải trả `failed(blocked)`; `FakeAdsService` trong `test/support/` trả kết quả theo kịch bản (tải được, không có quảng cáo, offline, bị chặn, hiện, đóng, nhận thưởng) và đếm lần gọi; contract test chung chạy cho `NoAdsService` và `FakeAdsService`

**Given** mọi yêu cầu quảng cáo
**When** adapter dựng request
**Then** request không cá nhân hoá (`npa=1`), không keyword, không content URL, không custom targeting; `maxAdContentRating` = `PG` [ASSUMPTION]; không gửi gì của sổ (FR-35, CR-4, AD-15, AD-32)
**And** Analytics (chỉ sau đồng ý, AD-17) chỉ có `ad_shown`, `ad_closed`, `ad_failed`, `ad_remove_ads_tapped`, `ad_reward_granted` với tham số `placement` và `reason`; test kiểm không có tham số nào khác

**Given** hàm thuần `adsEligibility(AdsContext)` trong `lib/domain/ads/`
**When** đánh giá
**Then** trả `allowed` chỉ khi đủ: `ads_enabled` bật; app mobile (không phải web); Gói của Hộ đang mở là Miễn phí (`HouseholdPlanReader`); người dùng không phải Thành viên trẻ em ở Hộ đó (`is_child`, khi FR-47 có; chưa có thì coi là không); đã có đồng ý xử lý cốt lõi (AD-24); S6 và S7 không đang hiện; ngược lại trả `blocked(lý do)` (`disabled`, `web`, `paid_plan`, `child`, `no_consent`, `locked`) (FR-35, FR-47, CR-8, AD-32)
**And** đổi Hộ, Gói đổi (mua Premium, chuyển Gói), Vai trò hay cờ trẻ em đổi → đánh giá lại ngay; từ `allowed` sang `blocked` thì mọi quảng cáo đang hiện biến mất ở lần dựng kế tiếp và quảng cáo đã tải bị `dispose`

**Given** Remote Config (qua `FeatureFlags` của Story 1.10)
**When** thêm khoá
**Then** có đủ khoá `ads_*` của AD-32 với mặc định đóng gói trong `featureFlagDefaults` và `remoteconfig.template.json` (test hiện có giữ hai bên bằng nhau); `ads_enabled` mặc định `false`, `ads_rewarded_enabled` mặc định `false`; hàm thuần `parseAdsConfig` đưa giá trị sai kiểu hay ngoài khoảng về mặc định và ghi một cảnh báo không có nội dung qua `ErrorReporter`; `ads_banner_screens` chỉ giữ giá trị trong `reports`, `accounts`, `book_periods` (FR-36, AD-14, AD-32)
**And** Remote Config không mở được chỗ "không bao giờ" nào của FR-35: không khoá nào bật quảng cáo ở màn nhập liệu, web, Gói trả phí, trẻ em

**Given** trạng thái quảng cáo trên máy (giờ ✕ thẻ native, bộ đếm video)
**When** đăng xuất hoặc xoá tài khoản
**Then** kho trạng thái quảng cáo (port `AdsStateStore`, adapter trên máy) bị dọn cùng dữ liệu trên máy của Story 1.8 (AD-15)

**Given** sổ tay vận hành
**When** story xong
**Then** có `docs/ads.md` (tiếng Anh như `docs/firebase-environments.md`), ngắn: tạo app và mã quảng cáo trên AdMob cho `prod`; mã thử cho `dev`; `app-ads.txt` (FR-48); chặn nhóm danh mục nhạy cảm (cờ bạc, vay tiêu dùng, tiền mã hoá) [ASSUMPTION]; bật SSV cho mã video có thưởng với URL của `admobRewardCallback` (Story 17.5); bảng khoá `ads_*`; thứ tự bật trên `prod` (cổng của epic này, do Vuong làm); khai Advertising ID trong mục An toàn dữ liệu của Google Play (PRD Q-ADS-2)

**Given** test
**When** chạy
**Then** unit test: `adsEligibility` cho từng lý do chặn và tổ hợp; `parseAdsConfig` cho mọi khoá (mặc định, sai kiểu, ngoài khoảng, `ads_banner_screens` lạ); request luôn `npa=1` (qua một hàm thuần dựng tuỳ chọn request); sự kiện Analytics chỉ có `placement`, `reason`; contract test `AdsService`; test `check_imports`. Không có widget hay màn mới nên không có golden; `integration_test` của story này: khởi động app `dev` với `FakeAdsService` và `ads_enabled` tắt → không có khung quảng cáo nào trên Home, Sổ, Báo cáo, Tài khoản (`takeScreenshot` Home)

### Story 17.2: Thẻ quảng cáo native ở Trang chủ và Sổ

As a Thành viên ở Hộ dùng Gói Miễn phí,
I want quảng cáo ở Trang chủ và Sổ chỉ là một thẻ nhỏ có nhãn rõ ràng, không chen vào giữa các Giao dịch,
So that tôi vẫn đọc sổ dễ dàng và không bao giờ nhầm quảng cáo với một khoản chi.

**Acceptance Criteria:**

**Given** DESIGN.md có `ad-label` và `ad-native-card` (sprint-change-proposal-2026-12-11-ads.md)
**When** dựng widget `AdNativeCard` trong `lib/presentation/ads/`
**Then** thẻ dùng đúng token: nền cùng khối ngày (`surface-container-lowest`; tối `surface-container`), viền đứt 1px `outline`, bo `rounded.md`, không bóng, cao tối thiểu 64 và lớn lên theo cỡ chữ; dòng đầu là chip `ad-label` "QC" (en "Ad") rồi tiêu đề `label-lg`; dòng phụ `body-sm` một dòng; nút hành động `button-secondary`; nút ✕ 20 (vùng chạm 48, nhãn đọc "Ẩn quảng cáo"); dưới thẻ link chữ "Bỏ quảng cáo" `body-sm` `primary` (vùng chạm 48); nội dung quảng cáo do `AdsService.buildView` dựng, app không vẽ đè lên (UX-DR466, UX-DR467, UX-DR472)
**And** thẻ không có số tiền, icon Danh mục, tổng ngày; không chọn được ở chế độ chọn nhiều; không tính vào tổng nào
**And** cách dựng phần quảng cáo (template nhỏ của SDK tô theo theme, hay layout native riêng trên Android) chọn trong story và ghi lại ở DESIGN O-15; mạng quảng cáo phải nhận chữ "QC", nếu không thì dùng "Quảng cáo" [ASSUMPTION]

**Given** Home ở Gói Miễn phí, cổng `adsEligibility` cho phép, `ads_home_native_enabled` bật, một quảng cáo native đã tải xong lúc Home dựng
**When** mở Home
**Then** một `ad-native-card` nằm ngay dưới khối "Giao dịch gần đây", trên "Số dư"; expanded hai cột: cuối cột trái; không bao giờ trên Period card, "Ghi nhanh", hàng Mẫu hay "Giao dịch gần đây"; vị trí của Period card và "Ghi nhanh" ở 360 × 800 không đổi so với khi không có quảng cáo (FR-35, UX-DR467)
**And** quảng cáo tải xong sau khi Home đã dựng thì không chèn vào lúc đó, để lần dựng Home sau [ASSUMPTION]; đang tải hay tải lỗi (`no_fill`, `offline`, `blocked`, `error`) → không có thẻ, không khung chờ, không chỗ trống, không thông báo

**Given** Sổ › Ngày ở Gói Miễn phí, `ads_book_native_enabled` bật, Kỳ đang xem có N khối ngày có Giao dịch
**When** hiện danh sách
**Then** hàm thuần `bookAdSlots(N, cấu hình)` cho vị trí chèn sau khối thứ 8, 16, 24 (theo `ads_book_native_every_days`), tối đa 3 (theo `ads_book_native_max_per_period`); N < 8 → không thẻ; thẻ nằm giữa hai khối, cách khối trên `space-sm`, không bao giờ trong một khối hay trên `book-toolbar`; mỗi vị trí chỉ có thẻ khi quảng cáo cho vị trí đó đã tải (FR-35, UX-DR468)
**And** kết quả tìm, lọc và chế độ chọn nhiều không có thẻ [ASSUMPTION]; Lịch, Tuần, Tháng, Tổng kết, Notes không có thẻ native; đổi Kỳ → tính lại

**Given** một thẻ native đang hiện
**When** chạm ✕
**Then** thẻ biến mất ngay; mọi thẻ native (Home và Sổ) ẩn trên máy này trong `ads_native_dismiss_hours` giờ (mặc định 24) theo hàm thuần `nativeAdVisible(dismissedAt, now, cấu hình)`, không đồng bộ giữa các máy [ASSUMPTION]; tiêu điểm sang phần kế tiếp; Analytics `ad_closed` (FR-35, UX-DR467)

**Given** một thẻ native
**When** chạm "Bỏ quảng cáo"
**Then** mở `/plan` qua hàm kiểm route của AD-29; màn Gói chưa có (trước epic Gói) → link không hiện [ASSUMPTION]; Analytics `ad_remove_ads_tapped` (FR-33, FR-35)
**And** chạm nút hành động hay nội dung quảng cáo: SDK mở trang nhà quảng cáo; quay lại app thì về đúng chỗ cũ

**Given** Hộ có Gói trả phí, Thành viên trẻ em, bản web, chưa đồng ý, hoặc `ads_enabled` tắt
**When** mở Home hoặc Sổ
**Then** không có thẻ, không link "Bỏ quảng cáo", không giữ chỗ; bố cục giống hệt khi không có tính năng này (FR-35, CR-8)

**Given** trình đọc màn hình, cỡ chữ 200%, màn 360, sáng/tối, 5 chủ đề miễn phí
**When** hiện thẻ
**Then** thẻ đọc "Quảng cáo. <tiêu đề>. <dòng phụ>", rồi nút hành động, "Ẩn quảng cáo", "Bỏ quảng cáo"; không phải live region; chữ xuống dòng, không cắt; chữ `ad-label` đạt ≥ 4.5:1 trên nền chip và viền đứt đạt ≥ 3:1 trên nền thẻ ở mọi chủ đề miễn phí, sáng và tối (đo trong test từ theme, không thêm hàng vào hai bảng §Độ tương phản của DESIGN để `contrast_test` giữ số hàng) (NFR-11, UX-DR466)

**Given** test
**When** chạy
**Then** unit test `bookAdSlots` (N = 0, 7, 8, 15, 16, 24, 40; cấu hình 1 và 60; max 0) và `nativeAdVisible` với đồng hồ giả (23:59 giờ, 24:00 giờ, đổi cấu hình); widget test với `FakeAdsService`: Home có thẻ đúng chỗ, tải lỗi không có chỗ trống, quảng cáo tải muộn không chèn, ✕, "Bỏ quảng cáo" ẩn/hiện, Gói trả phí và trẻ em không có thẻ, Sổ có thẻ đúng sau khối 8 và 16 và không có trong kết quả lọc, semantics, 200%; test design-md cho `ad-label` và `ad-native-card` (test hiện có của DESIGN.md không sửa); golden `AdNativeCard` và Home có thẻ, compact sáng và tối
**And** `integration_test` (Emulator, `FakeAdsService` tải được, `ads_enabled` bật qua `FeatureFlags` giả): Home thấy thẻ dưới "Giao dịch gần đây" (`takeScreenshot`) → Sổ với 9 ngày có Giao dịch thấy một thẻ sau khối thứ 8 (`takeScreenshot`) → ✕ → cả hai nơi hết thẻ; đổi `FakeAdsService` sang `no_fill` → không có chỗ trống (`takeScreenshot`)

### Story 17.3: Banner mỏng ở Báo cáo, Tài khoản và danh sách Kỳ

As a Thành viên ở Hộ dùng Gói Miễn phí,
I want quảng cáo ở màn xem số liệu chỉ là một dải mỏng cố định phía dưới,
So that biểu đồ và số liệu vẫn đọc đủ, và tôi không gặp quảng cáo khi đang nhập.

**Acceptance Criteria:**

**Given** DESIGN.md có `ad-banner-slot`
**When** dựng `AdBannerSlot` trong `lib/presentation/ads/`
**Then** dải cố định ngay trên `bottom-nav`, nền `surface-container-low`, đường mảnh trên `outline-variant`; banner thích ứng theo bề rộng (khoảng 50 dp trên điện thoại, tối đa 64); SDK vẽ quảng cáo và nhãn của nó, app không vẽ đè (UX-DR469)

**Given** Gói Miễn phí, cổng cho phép, `ads_banner_enabled` bật
**When** mở màn gốc trong `ads_banner_screens`: Báo cáo (ba tab Báo cáo, Xu hướng, Ngân sách), Tài khoản (S24, cả đoạn Tài khoản tiền và Quỹ [ASSUMPTION]), Sổ › Tuần và Tháng (danh sách Kỳ, UX-Q40 [ASSUMPTION])
**Then** banner hiện khi đã tải; nội dung cuộn của màn có đệm dưới bằng chiều cao banner nên hàng cuối, biểu đồ và chú giải không bị che (FR-35, UX-DR469)
**And** không có banner ở màn nào khác: Home, Sổ › Ngày, Lịch, Tổng kết, Notes, màn con (S12, S26, S27, sửa Ngân sách), S11, mọi form, hub "Hộ và Cài đặt" và màn con, S35, Trợ lý AI

**Given** banner đang hiện
**When** bàn phím mở (ví dụ ô tìm), S6 phủ, chế độ chọn nhiều thay bottom-nav bằng `batch-action-bar`, hoặc tải lỗi
**Then** banner ẩn và không giữ chỗ; điều đó hết thì banner hiện lại nếu còn quảng cáo đã tải; tải lỗi thì thử lại khi màn dựng lại hoặc có mạng lại, không thử liên tục [ASSUMPTION] (FR-35)

**Given** expanded (máy tính bảng Android)
**When** mở các màn trên
**Then** banner ở cuối vùng nội dung, rộng theo cột nội dung, không dưới sidebar [ASSUMPTION]; bản web không bao giờ có banner

**Given** Gói trả phí, trẻ em, web, chưa đồng ý, `ads_enabled` hoặc `ads_banner_enabled` tắt, hoặc màn không có trong `ads_banner_screens`
**When** mở các màn trên
**Then** không có banner, không đệm dưới thừa (FR-35)

**Given** trình đọc màn hình và cỡ chữ 200%
**When** banner hiện
**Then** banner là một vùng đọc "Quảng cáo" rồi nội dung SDK cung cấp; thứ tự tiêu điểm: nội dung màn → banner → bottom-nav; cỡ chữ lớn không làm banner che nội dung (NFR-11)

**Given** test
**When** chạy
**Then** unit test hàm thuần `bannerVisible(màn, bàn phím, khoá, chọn nhiều, cấu hình)`; widget test với `FakeAdsService`: từng màn được phép có banner, màn không được phép không có, bàn phím mở thì ẩn, chọn nhiều thì ẩn, tải lỗi không chỗ trống, đệm dưới bằng chiều cao banner (hàng cuối danh sách cuộn tới được, không bị che), Gói trả phí không có; test design-md cho `ad-banner-slot`; golden Báo cáo có banner, compact sáng và tối
**And** `integration_test` (Emulator, `FakeAdsService`): Báo cáo có banner (`takeScreenshot`) → Tài khoản có banner → Sổ › Tháng có banner, Sổ › Ngày không có (`takeScreenshot`) → mở S11 bằng [+] → không có banner → lưu → về màn trước, banner còn

### Story 17.4: Video toàn màn sau khi lưu Giao dịch mới

As a Thành viên ở Hộ dùng Gói Miễn phí,
I want video quảng cáo chỉ thỉnh thoảng hiện sau khi tôi đã lưu xong, không bao giờ lúc đang ghi,
So that ghi sổ vẫn nhanh, và quảng cáo không làm tôi bỏ app.

**Acceptance Criteria:**

**Given** hàm thuần `interstitialDecision(InterstitialState, SaveEvent, cấu hình, now)` trong `lib/domain/ads/` (AD-32)
**When** một lần lưu xảy ra
**Then** chỉ `SaveEvent` có `is_new`, `source = in_app_form` (S11 mở từ [+], Ghi nhanh, hàng Mẫu, tiêu đề ngày, "+ Ghi giao dịch", nút "Trả" ở S27), không `save_and_continue`, và `online` mới tính là lần lưu hợp lệ; hàm trả `show` chỉ khi đây là lần hợp lệ thứ `ads_interstitial_min_saves` (4) trở lên kể từ lần hiện trước (hay từ khi cài), đã ≥ `ads_interstitial_min_interval_minutes` (10) phút từ lần hiện trước, số lần trong ngày (giờ Việt Nam, UTC+7) < `ads_interstitial_max_per_day` (4), và Hộ đã tạo ≥ `ads_interstitial_grace_days` (3) ngày (`households/{hid}.created_at`); còn lại trả `skip(lý do)`; trạng thái mới chỉ đếm lần hợp lệ và chỉ ghi "đã hiện" khi video thật sự hiện (FR-35, UX-DR470)
**And** không bao giờ `show` khi: sửa, xoá, sao chép rồi sửa, sửa hàng loạt; ghi từ widget, thông báo ghi nhanh, ô Cài đặt nhanh, lối tắt biểu tượng app (`source = outside_entry`, AD-28); nhập file (`import`); xác nhận đề xuất từ AI (`proposal`); offline; app ở nền; nút "Lưu & tiếp" (khi S11 có nút này, UX-Q33)

**Given** lần lưu được `show` và một video đã tải sẵn (`preloadInterstitial` sau lần hiện trước và khi app vào foreground ở Gói Miễn phí)
**When** S11 lưu xong
**Then** form đóng như cũ, `snackbar` "Đã lưu" hiện trên màn trước trong `ads_interstitial_snackbar_ms` (800 ms), rồi `showInterstitial()`; video bỏ qua được sau 5 giây theo cài đặt mã quảng cáo, luôn có nút đóng; đóng xong ở lại đúng màn đó, snackbar không lặp lại, tiêu điểm như sau Lưu (UX-DR470)
**And** chưa có video tải sẵn → bỏ qua lần này, không chờ, không tính là đã hiện; lần lưu ghi vào outbox xong trước khi có video, video không bao giờ chặn hay làm chậm lần ghi (AD-20)
**And** người dùng rời màn, mở S11 lại, khoá app (S6) hay đưa app ra nền trong lúc snackbar → huỷ video lần này

**Given** expanded (máy tính bảng Android), form là `record-form-panel`
**When** lưu
**Then** cùng quy tắc; video hiện sau khi panel đóng

**Given** Gói trả phí, trẻ em, web, chưa đồng ý, `ads_enabled` hoặc `ads_interstitial_enabled` tắt
**When** lưu
**Then** không bao giờ có video; trạng thái không đổi (FR-35)

**Given** test
**When** chạy
**Then** unit test `interstitialDecision` với đồng hồ giả: lần hợp lệ thứ 1–3 bỏ qua, thứ 4 hiện; lần thứ 8 nhưng mới 9 phút 59 giây → bỏ qua, 10 phút → hiện; lần thứ 5 trong ngày bị chặn, qua 00:00 giờ Việt Nam thì được (kiểm cả 23:59 và 00:00 khi máy ở múi giờ khác); Hộ tạo 2 ngày 23 giờ trước → bỏ qua, đủ 3 ngày → hiện; mỗi nguồn và cờ trong "không bao giờ" không tính và không hiện; video không tải sẵn không ghi "đã hiện"; cấu hình 1, 0 và ngoài khoảng; widget test với `FakeAdsService`: snackbar "Đã lưu" trước, video sau 800 ms, huỷ khi rời màn, không có video khi Gói trả phí; test design-md cho `ad-interstitial`; không có golden mới (SDK vẽ video)
**And** `integration_test` (Emulator, `FakeAdsService` có video tải sẵn, đồng hồ giả, Hộ tạo 4 ngày trước): ghi 4 Giao dịch mới bằng [+] → sau lần 4 thấy snackbar rồi màn video giả (`takeScreenshot`) → đóng → về Home; ghi lần 5 ngay sau → không có video; sửa một Giao dịch → không có video; ghi từ hàng Mẫu ở chế độ offline của Emulator → không có video

### Story 17.5: Video có thưởng nhận thêm Lượt AI, xác minh ở máy chủ

As a Thành viên ở Hộ dùng Gói Miễn phí,
I want tự chọn xem một video để Hộ có thêm Lượt AI trong ngày,
So that tôi dùng Trợ lý AI nhiều hơn mà không phải mua Gói, và người gian lận không nhận được thưởng.

**Phụ thuộc:** epic Trợ lý AI (FR-37…FR-40: khung trò chuyện, bộ đếm Lượt AI của Hộ). Làm story này cùng hoặc sau epic đó; trước đó `ads_rewarded_enabled` tắt.

**Acceptance Criteria:**

**Given** Command `startRewardedAd` viết bằng `defineCommand` (kiểm đăng nhập, `server_updated_at`, một dòng `audit_log`, log có cấu trúc)
**When** app gọi với `hid`
**Then** Command kiểm người gọi là Thành viên đang hoạt động của Hộ, không phải Thành viên trẻ em, Hộ ở Gói Miễn phí, `ads_rewarded_enabled` bật, và Hộ chưa nhận quá `ads_rewarded_max_per_day` (3) lần thưởng trong ngày giờ Việt Nam; rồi tạo `reward_tickets/{ticket_id}` (UUID v7; `uid`, `hid`, `purpose: ai_uses`, `amount` = `ads_rewarded_ai_uses` (5), `status: pending`, `created_at`, `expires_at` = +1 giờ) và trả `ticket_id`; sai điều kiện → lỗi có loại (`permission-denied`, `failed-precondition`, `resource-exhausted`) (FR-40, AD-5, AD-32)

**Given** HTTP function `admobRewardCallback` (GET, ngoại lệ như endpoint MCP, AD-5)
**When** AdMob gọi callback SSV
**Then** hàm kiểm chữ ký ECDSA bằng khoá công khai của Google (cache theo `key_id`, URL khoá tiêm được để test), `ad_unit` thuộc danh sách của flavor, `custom_data` là vé `pending` chưa hết hạn, `user_id` khớp `uid` của vé, `transaction_id` chưa có trong `reward_transactions`; đủ thì trong một transaction Firestore: vé thành `granted`, tạo `reward_transactions/{transaction_id}`, cộng `amount` vào `households/{hid}/server/ai_usage/{yyyy-mm-dd}.bonus` (ngày giờ Việt Nam), ghi một dòng `audit_log` không có chữ ký hay token (AD-32)
**And** chữ ký sai, vé lạ, hết hạn, đã `granted`, `user_id` khác, `transaction_id` lặp → không cộng gì, log có cấu trúc, vẫn trả 200 [ASSUMPTION]; gọi lại cùng `transaction_id` không cộng hai lần

**Given** Rules
**When** client đọc hay ghi `reward_tickets`, `reward_transactions`, `server/ai_usage`
**Then** client không ghi được gì; chỉ người tạo vé đọc được vé của mình; có test Rules cho từng trường hợp (AD-6)

**Given** khung Trợ lý AI ở Gói Miễn phí trên app mobile, còn ≤ 1 Lượt AI hay đã hết, `ads_rewarded_enabled` bật, Hộ còn lần thưởng hôm nay, có mạng
**When** hiện số lượt còn lại
**Then** có `ad-rewarded-offer`: `button-secondary` icon `smart_display` "Xem video, nhận +5 Lượt AI" + dòng phụ "Còn N lần hôm nay"; không bao giờ tự mở video; offline → nút tắt kèm "Cần mạng" (FR-40, UX-DR471)
**And** chạm → `startRewardedAd` → `showRewarded(customData: ticket_id, userId: uid)` → xem hết → "Đang xác nhận…" → nghe vé tới khi `granted` → "+5 Lượt AI cho Hộ hôm nay", số lượt còn lại tăng (đọc từ bộ đếm của Trợ lý AI); đóng sớm, lỗi hay chưa `granted` sau 60 giây → "Chưa nhận được thưởng. Thử lại sau." [ASSUMPTION]; client không bao giờ tự cộng Lượt AI

**Given** Gói trả phí, trẻ em, web
**When** mở Trợ lý AI
**Then** không có lời mời video; Command từ chối nếu bị gọi thẳng (FR-35, FR-40, CR-8)

**Given** test
**When** chạy
**Then** Command test `startRewardedAd` qua `firebase-functions-test` trên Firestore Emulator (Gói trả phí, trẻ em, quá 3 lần, đổi ngày giờ Việt Nam với đồng hồ giả, vé đúng hình dạng, `audit_log`); test `admobRewardCallback` với cặp khoá ECDSA sinh trong test và URL khoá giả (chữ ký đúng, sai, `key_id` lạ, vé hết hạn, `user_id` khác, `transaction_id` lặp, gọi song song cùng `transaction_id` chỉ cộng một lần); test Rules; widget test lời mời (hiện, ẩn, offline, đang xác nhận, quá 60 giây) với `FakeAdsService` và kho vé giả; test design-md cho `ad-rewarded-offer`; golden lời mời, compact sáng và tối
**And** `integration_test` (Emulator, `FakeAdsService` trả `earned`, một bước test gọi `admobRewardCallback` trên Emulator với chữ ký từ khoá thử thay AdMob): hết Lượt AI → thấy lời mời (`takeScreenshot`) → xem → "+5 Lượt AI" (`takeScreenshot`); không test nào gọi AdMob thật

### Story 17.6: Banner AdSense trên bản web

As a chủ sản phẩm (Vuong),
I want Hộ ở Gói Miễn phí thấy banner AdSense trên bản web, trừ các tài khoản tôi tặng Gói,
So that bản web, nơi app đang được dùng, cũng có nguồn thu.

Quyết định của Vuong, 29/12/2026 (sprint-change-proposal-2026-12-29-web-ads.md); thay các câu "web không bao giờ có banner" của Story 17.1 và 17.3.

**Acceptance Criteria:**

**Given** bản web, `ads_enabled` và `ads_web_enabled` bật, Hộ Miễn phí, điều khoản phiên bản 2 đã đồng ý, Hộ không bật Ăn uống
**When** mở màn có banner (`ads_banner_screens`)
**Then** script AdSense được thêm một lần rồi banner hiện trong `ad-banner-slot`; yêu cầu không cá nhân hoá; mạng không có quảng cáo thì khung biến mất

**Given** Hộ có Gói trả phí hoặc được tặng, Hộ bật Ăn uống (hay chưa biết), điều khoản cũ, hoặc một trong hai công tắc tắt
**When** mở bất kỳ màn nào
**Then** không có banner và script của Google không được thêm vào trang

**Given** `config/app.policy_version` lên 2
**When** Người dùng mở app
**Then** S2 hiện lại, có đoạn "Quảng cáo trên bản web" nói mã của Google đọc được gì; chính sách bảo mật có mục Quảng cáo

**Given** bản dựng không có `ADSENSE_CLIENT`
**When** mở màn có banner
**Then** `dev` hiện banner mẫu do app vẽ, `prod` không hiện gì

**Given** test
**When** chạy
**Then** unit test cổng và provider cho từng điều kiện web; test trình duyệt cho adapter với script giả; không test nào gọi Google

## Epic 18: Nguồn quyền lợi Gói, mã ưu đãi và trang quản trị

Gói trả phí của một Hộ đến từ mua, quà tặng của OurMoney hay mã ưu đãi; người vận hành có trang quản trị trên bản web để xem thống kê sử dụng, tặng và thu hồi Premium, tạo mã ưu đãi và xử lý dấu hiệu gian lận, mà không bao giờ thấy dữ liệu sổ của gia đình nào. Quyết định của Vuong, 11/12/2026 (sprint-change-proposal-2026-12-11-ads.md, phần B): Premium miễn phí cho gia đình Vuong, quà tặng Premium trong khuyến mãi, cấp và thu hồi từ trang quản trị; trang quản trị có số người dùng, thời lượng và tần suất dùng; thu hồi Premium khi phát hiện gian lận. Mọi chi tiết cách làm là `[ASSUMPTION]`. Chỉ có ở OurMoney, không theo Money Manager.

**Vì sao là epic riêng, không gộp vào Epic 17:** Epic 17 (quảng cáo) xây sau công tắc và chỉ cần port Gói; epic này là nền quyền lợi Gói và công cụ vận hành, dùng được độc lập (tặng Premium cho gia đình khi giới hạn Gói bật) và là điều kiện để bật quảng cáo trên `prod` (không quảng cáo khi Hộ có Premium từ bất kỳ nguồn nào). Tách hai epic giữ mỗi PR của `run_epic.sh --batch` vừa sức review. Làm trước epic Gói trả phí (màn mua, FR-33); màn mua sau này chỉ thêm nguồn `store` vào mô hình của Story 18.1.

**Phụ thuộc:** Epic 2 (Hộ, Thành viên, Command), Story 1.6 (đồng ý), Story 1.10 (Remote Config), Story 12.9 (port `HouseholdPlanReader`). Bật thống kê trên `prod` cần chính sách bảo mật có mục CR-11 và Vuong quyết PRD Q-ADM-1. Đặt claim `admin` trên `prod` là việc "Ask Vuong".

**FRs:** FR-33 (phần quyền lợi do máy chủ quyết), FR-34, FR-69, FR-70, FR-71 · **CR:** CR-2, CR-11 · **Kiến trúc:** AD-1, AD-3, AD-5, AD-6, AD-7, AD-15, AD-17, AD-23, AD-24, AD-29, AD-33, AD-34 · **UX-DR:** UX-DR473–UX-DR480; component `settings-row`, `confirm-dialog`, `text-field`, `chart-frame`, `admin-stat-tile`, `empty-state`, `page-layout`

**Quy tắc chung của epic:** mọi ghi vào nguồn Gói, mã ưu đãi và dữ liệu quản trị đi qua Command, webhook hay job (AD-5); client chỉ đọc `households/{hid}/server/plan` và nguồn của chính mình; Command quản trị kiểm claim `admin` và ghi `audit_log`; không Command quản trị nào đọc dữ liệu sổ hay tên Hộ; mọi hàm tính (Gói hiệu lực, thống kê, luật gian lận) là hàm thuần với đồng hồ tiêm vào; Command, webhook, job test trên Emulator qua `firebase-functions-test`; mỗi collection mới có test Rules; không test nào gọi RevenueCat, GA4 hay AdMob thật; mỗi màn có bố cục compact và expanded; golden Windows ở story, Linux ở bước QA.

### Story 18.1: Quyền lợi Gói từ nhiều nguồn

As a Thành viên của một Hộ,
I want Hộ có Premium dù Premium đến từ mua, quà tặng hay mã ưu đãi, và thấy rõ nguồn và hạn,
So that gia đình tôi dùng được Premium được tặng, và app luôn biết đúng Gói của Hộ.

**Acceptance Criteria:**

**Given** collection `entitlements/{id}` theo AD-33
**When** máy chủ tạo hay sửa một nguồn
**Then** document có `owner_uid`, `source` (`store` · `grant` · `promo`), `tier`, `applied_hid`, `starts_at`, `expires_at` (null chỉ với `grant`), `revoked_at`, `revoked_by`, `reason`, `store_ref`, `promo_batch_id`, `created_by`, `created_at`, `server_updated_at`; ID UUID v7; Rules: client không ghi, chỉ `owner_uid` đọc bản của mình; có test Rules (FR-69, AD-6, AD-7, AD-33)

**Given** hàm thuần `effectivePlan(nguồn, now)` trong `lib/domain/plan/` và bản TypeScript trong `functions/src/plan/`
**When** tính Gói của một Hộ
**Then** nguồn còn hiệu lực là chưa thu hồi, `starts_at ≤ now`, `expires_at` null hoặc > now, chủ còn là Thành viên đang hoạt động; trả tier cao nhất (`ai_ultra_plus` > `premium` > `free`), bằng nhau thì hạn xa nhất (null xa nhất), kèm `source` và `expires_at` của nguồn được chọn; không nguồn nào → `free` (FR-33, FR-69)
**And** hai bản chạy cùng bộ ca thử `test/fixtures/effective_plan_cases.json` (ít nhất: không nguồn; một grant trọn đời; grant hết hạn đúng lúc `now`; promo + store khác tier; hai nguồn cùng tier khác hạn; nguồn bị thu hồi; chủ đã rời Hộ); test Dart và test TS đọc cùng file

**Given** một nguồn hay Thành viên của Hộ đổi (tạo, áp, đổi Hộ, thu hồi, hết hạn, rời Hộ, bị xoá, xoá tài khoản)
**When** Command, webhook hay job xử lý xong
**Then** hàm máy chủ `recomputeHouseholdPlan(hid)` ghi `households/{hid}/server/plan` (`tier`, `source`, `expires_at`, `sources` rút gọn, `server_updated_at`) trong cùng transaction; các Command Thành viên hiện có (`leaveHousehold`, `removeMember`, `deleteAccount`, `deleteHousehold`) gọi nó và đưa nguồn của người rời về chưa áp; có Command test cho từng đường (FR-34, AD-33)

**Given** Command `applyEntitlement(entitlement_id, hid)` (`defineCommand`, cần mạng)
**When** người nhận áp nguồn của mình cho một Hộ
**Then** chỉ chủ nguồn gọi được; Hộ phải là Hộ người đó là Chủ hộ hoặc Người ghi (kể cả tạm khoá); nguồn bị thu hồi hay hết hạn bị từ chối; Hộ cũ và Hộ mới đều được tính lại; một dòng `audit_log` (FR-33, FR-69)
**And** khi một nguồn được tạo cho người chỉ có đúng một Hộ đủ điều kiện, máy chủ tự áp; nhiều Hộ → để chưa áp

**Given** app
**When** đọc Gói
**Then** adapter `FirestoreHouseholdPlanReader` thay `FreeHouseholdPlanReader` (Story 12.9) và adapter `ThemeEntitlement` P3 đọc `households/{hid}/server/plan` rồi chạy `effectivePlan(sources, now)` trên máy, nên Gói hết hạn đổi ngay cả khi job chưa chạy; offline dùng bản cache; chọn adapter theo Remote Config `plan_source_enabled` (mặc định `false`: vẫn luôn Miễn phí như P1–P2, để merge an toàn) (FR-25, FR-36, AD-29, AD-33)

**Given** job `expireEntitlements` (theo lịch, mỗi giờ)
**When** chạy
**Then** mọi Hộ có nguồn vừa hết hạn từ lần chạy trước được tính lại; không xoá nguồn; chạy lại không đổi kết quả (AD-33)

**Given** S23 Cài đặt Hộ và S55 Cài đặt › Gói (app Android và web)
**When** mở
**Then** S23 có hàng chỉ đọc "Gói" ("Premium · Quà tặng · đến 11/03/2027", "trọn đời", "Mua", "Mã ưu đãi", "Miễn phí") cho mọi Thành viên; S55 hiện Gói của Hộ đang mở và danh sách "Quà tặng và mã của bạn" (nguồn, hạn, "Đang áp cho Hộ <tên>" / "Chưa áp" / "Đã thu hồi"), nút "Áp cho Hộ" mở sheet chọn Hộ đủ điều kiện rồi gọi `applyEntitlement`; offline nút tắt kèm "Cần mạng"; thu hồi hiện "Đã thu hồi" + "Liên hệ hỗ trợ nếu bạn nghĩ đây là nhầm lẫn" [ASSUMPTION] (FR-33, FR-69, UX-DR473, UX-DR474)

**Given** test
**When** chạy
**Then** unit test `effectivePlan` (Dart, đồng hồ giả, bộ ca JSON) và adapter đọc plan; TS test cùng bộ ca; Command test `applyEntitlement` và `recomputeHouseholdPlan` qua các Command Thành viên; job test `expireEntitlements` với đồng hồ giả; test Rules `entitlements` và `server/plan`; widget test S23 hàng Gói và S55 (mỗi trạng thái, offline, 200%, semantics); golden S55 compact sáng và tối
**And** `integration_test` (Emulator, `plan_source_enabled` bật): seed một `grant` Premium 3 tháng cho người dùng thử có hai Hộ → S55 thấy "Chưa áp" (`takeScreenshot`) → "Áp cho Hộ" → chọn Hộ → S23 của Hộ đó thấy "Premium · Quà tặng" (`takeScreenshot`); chủ đề trả phí mở được ở Hộ đó

### Story 18.2: Webhook RevenueCat cho Gói mua qua cửa hàng

As a chủ sản phẩm,
I want máy chủ ghi nhận mua, gia hạn, hết hạn, huỷ và hoàn tiền từ cửa hàng thành nguồn Gói `store`,
So that Gói mua đi chung mô hình với quà tặng và mã ưu đãi, và hoàn tiền được thu hồi đúng.

**Acceptance Criteria:**

**Given** HTTP function `revenueCatWebhook` (POST, ngoại lệ như `mcp`, AD-5)
**When** RevenueCat gọi
**Then** hàm kiểm header `Authorization` bằng bí mật `REVENUECAT_WEBHOOK_SECRET` (Secret Manager), so sánh thời gian hằng; sai → 401, không ghi gì; đúng → idempotent theo `event.id` qua `revenuecat_events/{event_id}` (chỉ máy chủ) (AD-33)

**Given** sự kiện hợp lệ với `app_user_id` = `uid`
**When** loại là `INITIAL_PURCHASE`, `RENEWAL`, `PRODUCT_CHANGE`, `UNCANCELLATION`
**Then** tạo hoặc cập nhật một nguồn `store` (`store_ref` = mã giao dịch gốc, `tier` theo entitlement RevenueCat `premium` / `ai_ultra_plus`, `expires_at` theo sự kiện), tự áp nếu người đó chỉ có một Hộ đủ điều kiện, tính lại Gói (FR-33, FR-69)
**And** `EXPIRATION` → giữ nguồn, `expires_at` đã qua, tính lại; `CANCELLATION` không kèm hoàn tiền → chỉ ghi `will_renew: false` (vẫn hiệu lực tới hạn); `REFUND` hoặc `CANCELLATION` có hoàn tiền → `revoked_at`, `reason: store_refund`, tính lại, và tạo dấu hiệu gian lận `refund_after_use` nếu nguồn đã hiệu lực ≥ 3 ngày [ASSUMPTION] (Story 18.7 dùng); `TRANSFER` → chuyển nguồn sang `uid` mới, nguồn về chưa áp

**Given** `app_user_id` không phải `uid` có thật, hay sản phẩm lạ
**When** xử lý
**Then** trả 200, không ghi nguồn, log có cấu trúc không có dữ liệu thanh toán; sự kiện được đánh dấu đã xử lý

**Given** sổ tay vận hành
**When** story xong
**Then** `docs/plans.md` (tiếng Anh) ghi: cấu hình webhook RevenueCat cho `dev` và `prod`, entitlement `premium` / `ai_ultra_plus`, cách hoàn tiền hay thu hồi trên Google Play Console và RevenueCat (OurMoney không tự thu hồi Gói mua), Offer Codes của Apple cho iOS sau này

**Given** test
**When** chạy
**Then** test HTTP function trên Emulator với payload mẫu từng loại sự kiện (ghi trong `functions/test/fixtures/revenuecat/`), bí mật sai, sự kiện lặp, `uid` lạ, gọi song song cùng `event.id`; Gói Hộ được tính lại đúng; không gọi RevenueCat thật; không có màn mới nên không widget test hay golden; `integration_test`: không có (không có giao diện; Story 18.1 đã phủ hiển thị Gói)

### Story 18.3: Quyền quản trị và khung trang quản trị

As a chủ sản phẩm,
I want một trang quản trị chỉ người được cấp quyền vào được, mọi thao tác đều có nhật ký,
So that tôi vận hành OurMoney an toàn mà không ai, kể cả tôi, xem được sổ của gia đình khác.

**Acceptance Criteria:**

**Given** script `tool/admin/set_admin_claim.ts` (Node 24, `firebase-admin`)
**When** chạy `--project <id> --email <email>` (hoặc `--revoke`)
**Then** đặt hoặc bỏ custom claim `admin: true` cho tài khoản đó, giữ các claim khác, in kết quả, ghi một dòng `audit_log` (`actor: script`); từ chối project không có trong danh sách `dev` / `prod`; README ngắn ở đầu file nói chạy trên `prod` là việc "Ask Vuong" (AD-34)
**And** không Command hay màn nào cấp claim

**Given** `defineCommand` (`functions/src/command/`)
**When** thêm tuỳ chọn `requireAdmin` và `requireRecentAuthMinutes`
**Then** Command có `requireAdmin` từ chối (`permission-denied`) khi token không có `admin === true`; có `requireRecentAuthMinutes: 15` thì từ chối (`unauthenticated`, lý do `reauth`) khi `auth_time` cũ hơn; mỗi lần gọi thành công ghi `audit_log` có `actor_uid`, `action`, `target`, `reason`; không có đường xoá `audit_log` (Rules từ chối, không Command xoá) (AD-5, AD-34)

**Given** Rules
**When** client đọc hay ghi `admin_stats_daily`, `admin_user_meta`, `fraud_flags`, `promo_*`, `revenuecat_events`, `audit_log`
**Then** mọi truy cập trực tiếp bị từ chối, kể cả với token có claim `admin`; claim `admin` không mở thêm quyền đọc sổ của Hộ người đó không thuộc; có test Rules cho từng collection và cho "admin đọc `transactions` của Hộ khác bị từ chối" (AD-6, AD-34)

**Given** bản web, người dùng có claim `admin`
**When** mở app
**Then** có mục "Quản trị" cuối sidebar (expanded) và hàng "Quản trị" cuối S34 (compact); `/admin` mở trang ngoài shell của Hộ: thanh trên "Quản trị OurMoney", chip môi trường (`dev` trung tính, `prod` `error-container`), nút "Về app"; điều hướng Tổng quan · Người dùng · Mã ưu đãi · Dấu hiệu gian lận (màn của Story 18.4–18.7; chưa có thì `empty-state`); app làm mới ID token khi mở `/admin` (FR-71, UX-DR475)
**And** người không có claim, app Android (UX-Q35 [ASSUMPTION], thay bởi Story 24.18): không có lối vào; gõ `/admin` → `/home` qua `redirect` của router; có unit test cổng

**Given** port `AdminApi` (`lib/services/admin_api.dart`) và adapter gọi callable (`lib/services/impl/admin/`)
**When** trang quản trị cần dữ liệu
**Then** mọi dữ liệu đi qua Command quản trị; `presentation/admin` không truy vấn Firestore; lỗi `reauth` mở hộp thoại đăng nhập lại rồi gọi lại một lần (AD-1, AD-34)

**Given** test
**When** chạy
**Then** TS test `defineCommand` với `requireAdmin` / `requireRecentAuthMinutes` (không claim, claim sai kiểu, `auth_time` 14 và 16 phút) và `audit_log`; test script với Auth Emulator; test Rules; unit test cổng router; widget test khung trang (có claim, không claim, compact, expanded, semantics); golden khung trang expanded sáng và tối
**And** `integration_test` (web, Emulator, `AdminApi` giả): tài khoản thường không thấy "Quản trị", `/admin` về Trang chủ; tài khoản có claim (đặt bằng Auth Emulator) thấy "Quản trị" → khung trang (`takeScreenshot`)

### Story 18.4: Dấu ngày dùng và thống kê cho trang quản trị

As a chủ sản phẩm,
I want xem có bao nhiêu người dùng, họ dùng thường xuyên ra sao và trên nền tảng nào,
So that tôi biết app có được dùng thật không mà không phải đọc dữ liệu của ai.

**Acceptance Criteria:**

**Given** app đã đăng nhập, `usage_markers_enabled` (Remote Config, mặc định `false` tới khi chính sách bảo mật có CR-11; dấu ngày dùng là xử lý cốt lõi, không cần đồng ý riêng — Q-ADM-1)
**When** app vào foreground và ngày hôm nay (giờ Việt Nam) khác ngày đã ghi trên máy
**Then** app ghi một lần: `users/{uid}.last_active_on` = `YYYY-MM-DD` và `users/{uid}/activity/{YYYY-MM}` với `days` (`arrayUnion` số ngày) và `platforms` (`arrayUnion` `android` · `web` · `ios`); không số tiền, không nội dung; offline thì ghi khi có mạng; không ghi lặp trong ngày (CR-11, AD-34, UX-DR476)
**And** lần đầu trong ngày có thêm, sửa hoặc xoá giao dịch, `LedgerWriter` phát tín hiệu "đã ghi" (không kèm nội dung) và bộ ghi dấu thêm số ngày vào `recorded_days` của document tháng; ngày theo giờ Việt Nam trên máy lúc thao tác (ghi offline vẫn vào đúng ngày); tối đa 2 lần ghi dấu mỗi người mỗi ngày; không suy ngày dùng từ dữ liệu sổ (Vuong chốt 11/12/2026, AD-34)
**And** Rules: chỉ chính người đó ghi; `last_active_on` trong ±1 ngày của giờ máy chủ; `days` và `recorded_days` chỉ số 1–31; `platforms` chỉ ba giá trị; trường khác bị từ chối; có test Rules
**And** dấu ngày dùng không phụ thuộc đồng ý Analytics (Q-ADM-1); quyết định ghi hay không nằm ở một hàm thuần `shouldWriteUsageMarker`

**Given** job `aggregateAdminStats` (01:00 giờ Việt Nam)
**When** chạy cho ngày d (hôm qua)
**Then** ghi `admin_stats_daily/{d}` đúng AD-34: `users_total`, `households_total`, `signups`, `dau`, `wau`, `mau` (truy vấn `count()` trên `last_active_on`), `stickiness`, `recorders_dau`, `frequency_buckets` và `recording_buckets` (1, 2–7, 8–20, 21+), `platforms`, `premium_by_source`; ghi `admin_user_meta/{uid}` cho người dùng có hoạt động; xoá `activity` cũ hơn 13 tháng (PRD Q-ADM-3); chạy lại cùng ngày cho cùng kết quả (FR-71, AD-34)
**And** phép tính bucket và tỷ lệ là hàm thuần TS `functions/src/admin/stats.ts` với dữ liệu giả và đồng hồ giả; ngày tính theo giờ Việt Nam

**Given** Command `adminGetStats(from, to)` (`requireAdmin`)
**When** S56 Tổng quan mở
**Then** trả các document `admin_stats_daily` trong khoảng (tối đa 90 ngày); S56 hiện các `admin-stat-tile` (Người dùng, Hộ, Người dùng mới hôm qua, DAU, WAU, MAU, DAU/MAU, Người ghi sổ hôm qua), biểu đồ người dùng mới 30 ngày trong `chart-frame` có dạng bảng, nhóm số ngày dùng, nhóm số ngày ghi sổ, nền tảng, Premium theo nguồn, dòng "Số liệu đến hết ngày <d>, cập nhật lúc 01:00"; chưa có số liệu → `empty-state` (FR-71, UX-DR477)
**And** thẻ "Thời lượng sử dụng" chỉ có câu "Xem trên Google Analytics (chỉ gồm người đã đồng ý Analytics)" và link tới GA4 của project theo flavor (hằng lúc build), mở tab mới; app không tự đo thời lượng (AD-17, AD-34)

**Given** test
**When** chạy
**Then** unit test `shouldWriteUsageMarker` và bộ ghi dấu với đồng hồ giả (đổi ngày lúc 00:00 giờ Việt Nam khi máy ở múi giờ khác, không ghi lặp, offline; tín hiệu "đã ghi" từ `LedgerWriter` giả: lần ghi đầu thêm `recorded_days`, lần sau không ghi, ghi offline lúc 23:59 vào đúng ngày đó); TS test hàm thống kê (bucket biên 1, 2, 7, 8, 20, 21, 30; tháng chuyển; người không hoạt động); job test trên Emulator (seed 20 người dùng với dấu khác nhau → số đúng; xoá dấu 13 tháng); test Rules `activity`; Command test `adminGetStats` (không claim bị từ chối, khoảng > 90 ngày bị cắt); widget test S56 (có số, trống, 200%, semantics của ô số); test design-md cho `admin-stat-tile`; golden S56 expanded sáng và tối
**And** `integration_test` (web, Emulator, `AdminApi` giả trả số liệu mẫu): vào `/admin` → thấy các ô và biểu đồ (`takeScreenshot`); không gọi GA4 thật

### Story 18.5: Quản trị người dùng: tặng, thu hồi Premium, khoá tài khoản

As a chủ sản phẩm,
I want tìm một người dùng, tặng Premium cho gia đình hay khách hàng, thu hồi khi gian lận và khoá tài khoản xấu,
So that tôi tặng Premium cho gia đình và chặn lạm dụng mà không động tới sổ của ai.

**Acceptance Criteria:**

**Given** Command `adminSearchUsers(query)` (`requireAdmin`)
**When** S57 tìm theo email (≥ 3 ký tự, khớp đầy đủ hoặc tiền tố, tối đa 20 kết quả)
**Then** trả email, `uid`, ngày tạo, `last_active_on`, Gói; không liệt kê toàn bộ người dùng [ASSUMPTION]; S57 hiện danh sách `settings-row` (FR-71, UX-DR478)

**Given** Command `adminGetUser(uid)` (`requireAdmin`)
**When** mở S58
**Then** trả email, ngày tạo, `last_active_on`, `active_days_30`, nền tảng (`admin_user_meta`), trạng thái khoá (Admin Auth), cờ chặn đổi mã, các Hộ (ID rút gọn, Vai trò, số Thành viên; **không** tên Hộ), nguồn Gói (nguồn, tier, hạn, Hộ đang áp, lý do), dấu hiệu gian lận đang mở, 20 dòng `audit_log` gần nhất về người này; Command test kiểm nó không đọc collection sổ nào (FR-71, AD-34)

**Given** S58, admin chọn "Tặng Premium" (1 · 3 · 12 tháng · trọn đời) và nhập lý do (bắt buộc, ≤ 200 ký tự)
**When** xác nhận trong `confirm-dialog`
**Then** `adminGrantPlan(uid, tier: premium, duration, reason)` (`requireAdmin`, `requireRecentAuthMinutes: 15`) tạo nguồn `grant` (`expires_at` null với trọn đời), tự áp nếu người đó có đúng một Hộ đủ điều kiện, tính lại Gói, ghi `audit_log`; người nhận thấy nguồn ở S55 và Hộ có Premium trong vòng 1 phút (FR-69, FR-71)

**Given** một nguồn `grant` hoặc `promo` đang hiệu lực
**When** admin chọn "Thu hồi" + lý do
**Then** `adminRevokeEntitlement(entitlement_id, reason)` đặt `revoked_at`, `revoked_by`, `reason`, tính lại Gói, ghi `audit_log`; Hộ về nguồn còn lại hay Miễn phí theo FR-34 (FR-69, FR-71)
**And** nguồn `store` không có nút Thu hồi; thay bằng link "Mở Google Play Console" và "Mở RevenueCat" (URL hằng theo flavor); Command từ chối thu hồi `store` (`failed-precondition`)

**Given** S58
**When** admin chọn "Khoá tài khoản" / "Mở khoá" hoặc "Chặn đổi mã" / "Bỏ chặn" + lý do
**Then** `adminSetUserDisabled(uid, disabled, reason)` gọi Admin Auth `updateUser({disabled})` và thu hồi refresh token khi khoá; `adminSetRedeemBlocked(uid, blocked, reason)` ghi cờ trên `admin_user_meta/{uid}` mà `redeemCode` đọc; cả hai ghi `audit_log`; không xoá dữ liệu; admin không khoá được chính mình (FR-71, AD-34)

**Given** phiên đăng nhập của admin cũ hơn 15 phút
**When** gọi một thao tác thay đổi
**Then** hộp thoại đăng nhập lại, rồi gọi lại một lần; huỷ → không làm gì (AD-34)

**Given** test
**When** chạy
**Then** Command test trên Emulator (Auth Emulator + Firestore Emulator): mỗi Command với không claim, `auth_time` cũ, đối tượng lạ, lý do trống, thu hồi `store` bị từ chối, tự khoá mình bị từ chối, `audit_log` đúng, Gói được tính lại, không đọc collection sổ; widget test S57, S58 (mỗi trạng thái nguồn, hành động, hộp thoại lý do, đăng nhập lại); golden S58 expanded sáng và tối
**And** `integration_test` (web, Emulator, `AdminApi` thật gọi Command trên Emulator, admin đặt claim bằng Auth Emulator): tìm người dùng thử → S58 (`takeScreenshot`) → "Tặng Premium" 3 tháng + lý do → hàng nguồn mới (`takeScreenshot`) → "Thu hồi" → "Đã thu hồi"; đăng nhập bằng người dùng thử → S23 của Hộ đó về "Miễn phí"

### Story 18.6: Mã ưu đãi: tạo lô và đổi mã

As a chủ sản phẩm,
I want tạo một lô mã Premium cho đợt khuyến mãi, và người dùng nhập mã trong app để nhận Premium,
So that tôi tặng Premium hàng loạt mà mã không bị đoán hay dùng lặp.

**Acceptance Criteria:**

**Given** S59, admin nhập tiền tố (2–8 chữ A–Z), số mã (1–10.000), thời hạn (1 · 3 · 12 tháng), hạn đổi, số lần dùng mỗi mã (mặc định 1), lý do
**When** "Tạo lô"
**Then** `adminCreatePromoBatch` (`requireAdmin`, `requireRecentAuthMinutes: 15`) tạo `promo_batches/{batch_id}` và từng `promo_codes/{code_hmac}` (HMAC-SHA256 với `PROMO_CODE_PEPPER` trong Secret Manager; không lưu mã gốc); mã dạng `PREFIX-XXXX-XXXX-XXXX` (Crockford base32, 60 bit ngẫu nhiên từ `crypto.randomBytes`); trả mã gốc **một lần**; S59 hiện chúng với "Tải CSV" và cảnh báo "Mã chỉ hiện một lần"; ghi `audit_log` không chứa mã (FR-70, AD-33, UX-DR479)

**Given** S59
**When** xem lô, "Tắt lô", hoặc dán một mã rồi "Tắt mã"
**Then** `adminListPromoBatches` trả số đã đổi và danh sách lần đổi (email, thời điểm); `adminSetPromoDisabled(batch_id | code, reason)` đặt `disabled_at`; mã đã đổi trước đó không bị thu hồi (thu hồi từng nguồn ở S58) (FR-70)

**Given** người dùng ở S55 trên bản web hoặc app Android, có mạng
**When** nhập mã (tự viết hoa, bỏ khoảng trắng và gạch) và "Đổi mã"
**Then** `redeemCode(code, device_hash, hid?)` kiểm App Check trong handler (thiếu hay sai → đếm một lần thất bại cho Story 18.7, từ chối), chuẩn hoá → HMAC, kiểm lô còn hạn và chưa tắt, mã chưa tắt và còn lượt, người gọi chưa đổi mã nào trong lô, người gọi không bị chặn; giới hạn 5 lần mỗi giờ theo `uid`, 10 lần mỗi ngày theo `device_hash` [ASSUMPTION]; đủ thì trong một transaction: tăng `uses`, tạo `promo_redemptions` và nguồn `promo` (`expires_at` = bây giờ + thời hạn), tự áp nếu được, tính lại Gói, `audit_log` (FR-69, FR-70, AD-33)
**And** kết quả hiện đúng câu của EXPERIENCE: thành công "Đã nhận Premium 3 tháng cho Hộ <tên>" hoặc "Chọn Hộ để áp"; lỗi `invalid` "Mã không đúng", `expired` "Mã đã hết hạn", `used_up` "Mã đã dùng hết lượt", `already_redeemed` "Bạn đã dùng một mã của đợt này", `blocked` "Tài khoản này không đổi được mã", `rate_limited` "Bạn thử quá nhiều lần. Thử lại sau 1 giờ"; không câu nào lộ mã khác có tồn tại; offline nút tắt "Cần mạng" (UX-DR474)
**And** `device_hash` = HMAC của `deviceId` (của `users/{uid}/devices`) do máy chủ tính lại từ `deviceId` gửi lên, không tin giá trị băm từ client [ASSUMPTION]

**Given** app iOS (khi có)
**When** mở S55
**Then** không có hàng "Nhập mã ưu đãi" và không có link ra ngoài để đổi mã (App Store 3.1.1); Gói đổi ở nơi khác vẫn hiện; ghi chú cho epic iOS: ưu đãi trên iOS dùng Offer Codes của Apple (FR-70)

**Given** test
**When** chạy
**Then** TS test sinh mã (định dạng, không trùng trong 10.000, chuẩn hoá) và HMAC; Command test trên Emulator: tạo lô (không claim, quá 10.000, lý do trống, `audit_log` không có mã), đổi mã cho từng lỗi, giới hạn tần suất với đồng hồ giả, hai người đổi song song mã còn 1 lượt chỉ một người được, App Check thiếu bị đếm; test Rules `promo_*`; widget test sheet đổi mã (mọi câu lỗi, offline, chuẩn hoá đầu vào, iOS không có hàng) và S59 (tạo, mã hiện một lần, tắt); golden sheet đổi mã compact và S59 expanded, sáng và tối
**And** `integration_test` (Emulator): admin tạo lô 2 mã (`takeScreenshot` mã hiện một lần) → người dùng thử đổi mã thứ nhất ở S55 → "Đã nhận Premium" và S23 có "Premium · Mã ưu đãi" (`takeScreenshot`) → đổi mã thứ hai cùng lô → "Bạn đã dùng một mã của đợt này"

### Story 18.7: Dấu hiệu gian lận và xử lý tay

As a chủ sản phẩm,
I want máy chủ tự đánh dấu hành vi đáng ngờ quanh mã ưu đãi và hoàn tiền, còn tôi quyết định xử lý,
So that tôi thu hồi Premium khi có gian lận mà không phạt nhầm ai tự động.

**Acceptance Criteria:**

**Given** luật dấu hiệu là hàm thuần TS (`functions/src/admin/fraud.ts`) với đồng hồ giả
**When** `redeemCode`, `revenueCatWebhook` hay một Command bị giới hạn bởi Gói xử lý
**Then** tạo `fraud_flags/{id}` (`kind`, `uid`, `evidence` chỉ số đếm và ID, `status: open`, `created_at`) khi: `shared_device` ≥ 3 tài khoản đổi mã từ cùng `device_hash` trong 30 ngày; `redeem_burst` ≥ 5 lần đổi trong 10 phút của một `uid`; `app_check_failures` ≥ 3 lần App Check thất bại khi đổi mã trong 24 giờ; `refund_after_use` (Story 18.2); `plan_mismatch` một Command nhận Gói client khai khác Gói máy chủ; không tạo trùng khi đã có dấu `open` cùng `kind` và `uid`; ngưỡng [ASSUMPTION] (FR-71, AD-34)
**And** không dấu nào tự thu hồi, tự khoá hay tự chặn

**Given** S60 (`adminListFraudFlags`, `requireAdmin`)
**When** mở
**Then** danh sách dấu đang mở: câu thường theo loại ("3 tài khoản đổi mã từ cùng một thiết bị"), email người dùng, thời điểm, số đếm; chạm → S58 của người đó, nơi có các hành động của Story 18.5 (UX-DR480)
**And** "Bỏ qua" hoặc "Đã xử lý" + ghi chú (bắt buộc) → `adminResolveFraudFlag(id, status, note)` đổi `status`, ghi `resolved_by`, `audit_log`; trống → `empty-state` "Không có dấu hiệu nào đang mở"

**Given** test
**When** chạy
**Then** TS unit test từng luật ở ngưỡng (2 và 3 tài khoản, 4 và 5 lần, 30 ngày biên, không tạo trùng); Command test `adminListFraudFlags`, `adminResolveFraudFlag` (không claim, ghi chú trống, `audit_log`); test Rules `fraud_flags`; widget test S60 (có dấu, trống, xử lý, 200%); golden S60 expanded sáng và tối
**And** `integration_test` (web, Emulator): ba tài khoản thử đổi mã với cùng `deviceId` → S60 có một dấu `shared_device` (`takeScreenshot`) → chạm → S58 → thu hồi nguồn `promo` + "Đã xử lý" → dấu biến khỏi danh sách

## Epic 19: Giao diện Calm Layers

Làm mới thị giác cả app theo "Calm Layers": ba tầng (nền màn → thẻ trắng chứa mọi nhóm nội dung → ô nhập lõm), nút tách khỏi ô nhập (nút chính đặc, nút phụ tonal, nút nguy hiểm tonal hồng, bỏ nút chỉ có viền), chữ tương phản cao (≥ 5.5:1), một con số chính mỗi màn với `hero-card` navy viền champagne, một kiểu bộ chọn chế độ, chủ đề màu chỉ đổi màu nhấn, font Inter đóng gói trong app. Quyết định của chủ sản phẩm, 11/12/2026 (sprint-change-proposal-2026-12-11-calm-layers.md; mockup `ux-designs/.../mockups/calm-layers.html`). Money Manager parity: không áp dụng — đây là cách vẽ riêng của OurMoney; hành vi theo Money Manager giữ nguyên.

**Phạm vi chung cho mọi story của epic:** **chỉ thị giác**. Không đổi logic, use case, `LedgerStore`, `LedgerWriter`, Firestore, Rules, Functions, mô hình dữ liệu, ARB key hiện có (chỉ thêm chuỗi mới khi cần, ví dụ "Vùng nguy hiểm"), quyền theo Vai trò, luồng điều hướng hay tính năng PRD. Màu ngữ nghĩa (`income*`, `expense*`, `transfer`, `pending*`, `error*`, `chart-*`, `category-colors`) không đổi. Golden **đổi có chủ đích**: trong mỗi story chụp lại golden Windows; golden Linux chụp ở bước QA của epic (`run_epic.sh --batch`, `BATCH_BUILD_RULES`). Thứ tự story là thứ tự làm; 19.1 phải đi trước mọi story khác.

**FRs:** FR-25 (phần hiển thị), FR-6, FR-31 (vị trí nút, không đổi hành vi) · **NFR:** NFR-11 · **Kiến trúc:** không AD mới; chỉ `lib/presentation/` và `assets/fonts/` · **UX-DR:** UX-DR481–UX-DR496; component mới `grouped-list`, `danger-zone`, `segmented-control`, `hero-card`, `button-tonal`, `button-danger-tonal`, `bottom-action-bar`; `button-secondary` bỏ

### Story 19.1: Token Calm Layers, chủ đề chỉ đổi màu nhấn và font Inter

As a Thành viên,
I want app có nền, thẻ và chữ rõ ràng, giống nhau ở mọi chủ đề màu, với font dễ đọc,
So that tôi đọc nhanh, không thấy chỗ nổi chỗ chìm, và đổi chủ đề chỉ đổi màu nhấn.

*Nguồn: Sprint Change Proposal 11/12/2026 (Calm Layers), quyết định 1, 2, 3, 7, 8. UX-DR481–UX-DR485.*

**Acceptance Criteria:**

**Given** frontmatter DESIGN.md đã đổi trong PR tài liệu Calm Layers (47 + 47 màu, 14 token typography, `rounded` mới, `elevation` 8 + 8 có `level-hero`)
**When** làm story này
**Then** **cùng một thay đổi** (cùng PR) cập nhật hằng số trong `lib/presentation/theme/` (`design_tokens.dart`, `app_colors.dart`, `app_typography.dart`, `app_elevation.dart`, `app_theme.dart`) **và** mọi test đọc DESIGN.md: `test/support/design_md.dart` (nếu cần), `design_tokens_test.dart` (47 + 47 màu, 14 typography, font `Inter`, `rounded` 6 token mới, `elevation` 8 + 8), `contrast_test.dart` (38 hàng sáng, 39 hàng tối; bốn giới hạn sáng đã chấp nhận giữ nguyên tên cặp), các `*_design_md_test.dart` đọc khối component đã đổi (`book_toolbar`, `day_group`, `day_group_header`, `home`, `quick_entry_tile`, `settings_row`, `shell`, `amount`, `announcement_banner`, `category_colors`…), để `flutter test` xanh ngay sau merge; vì PR chỉ có tài liệu không chạy CI, story này không được tách khỏi PR mang token, và không PR code nào khác được merge vào `main` giữa hai việc đó (UX-DR481)

**Given** `color_themes.dart` (`flex_color_scheme` 9.0.0)
**When** dựng `ColorScheme` cho mọi chủ đề, sáng và tối
**Then** `blendLevel` 0 thay `levelSurfacesLowScaffold` blend 4; mọi vai trò bề mặt, chữ, đường viền (`surface`, `surfaceContainer*`, `onSurface`, `onSurfaceVariant`, `outline`, `outlineVariant`, `inverseSurface`, `onInverseSurface`) được ghi đè bằng token frontmatter; `AppColors.withColorScheme` chỉ lấy từ scheme sáu vai trò nhấn (`primary`, `on-primary`, `primary-container`, `on-primary-container`, `primary-fixed`, `on-primary-fixed-variant`); `on-surface-muted`, `group-title`, `danger-tonal`, `on-danger-tonal`, `hero-accent` (và `-dark`) là token cố định; test mới: với cả 11 chủ đề, mọi màu bề mặt và chữ của `AppColors` bằng đúng token frontmatter (UX-DR482)
**And** bộ chọn chủ đề (S34 › Chủ đề màu) giữ nguyên danh sách, thứ tự, khoá Premium, mặc định deepBlue, lưu `users/{uid}.theme_scheme` như cũ; chấm thứ ba của ô xem trước thành hero tí hon (ô bo `rounded.DEFAULT`, gradient hero của chủ đề, viền champagne 1px) (UX-DR482)
**And** cách vá tối của Story 4.20 bỏ đi: khối `day-group`, hàng đang chọn, hover tiêu đề ngày dùng cùng token ở hai chế độ như frontmatter (`backgroundDark` = `surface-container-lowest`, `selectedBackgroundDark` = `surface-container`, `hoverBackgroundDark` = `surface-container-low`); test tách tầng tối đo thẻ / nền ≥ 1.10 (đo 1.11) thay ngưỡng 1.12 cũ

**Given** `contrast_test.dart` và test mới cho từng chủ đề
**When** chạy với cả 11 chủ đề, sáng và tối
**Then** mọi hàng "pass" của hai bảng DESIGN đạt ngưỡng của hàng; thêm test: `primary` / `#FFFFFF` ≥ 4.5 (đo 6.43–6.50), `primary-dark` / `#1C1D21` ≥ 4.5 (9.86–9.93), `primary` / nền tonal (primary 10% trên thẻ) ≥ 5.5 (5.54–5.62), `on-primary-container-dark` / `primary-container-dark` ≥ 5.5 (7.20–7.31), trắng / gốc hero (`on-primary-fixed-variant`, bảng sáng) ≥ 5.5 (deepBlue 9.35), trắng 80% / gốc hero ≥ 5.5 (6.64), trắng / chip hero ≥ 5.5 (7.16); chủ đề nào trượt thì nâng một tông hoặc bỏ khỏi danh sách, ghi vào Design Notes `[ASSUMPTION]`; bảng màu icon Danh mục (Story 4.21) đo lại trên thẻ mới `#FFFFFF` / `#1C1D21`, vẫn ≥ 3:1 (UX-DR483)

**Given** font
**When** app chạy trên Android, web, offline
**Then** Inter (400/500/600/700/800, SIL OFL 1.1, giấy phép trong repo) nằm ở `assets/fonts/` và `pubspec.yaml` thay Plus Jakarta Sans; `appFontFamily` = Inter; không gọi Google Fonts lúc chạy; token `currency-*` và `display-*` có `FontFeature.tabularFigures()`, mọi chỗ hiện số tiền bằng kiểu chữ khác cũng có; Plus Jakarta Sans bị xoá khỏi asset (UX-DR484)
**And** golden kiểm dấu ở 100% và 200% với "Ở Ễ Ậ Ỗ Ữ Ỷ", "CHUYỂN KHOẢN NỘI BỘ", "Điều chỉnh số dư", "Quỹ riêng của Lan" cho mọi token typography (gồm `group-title`, `currency-display` 34/800): không dấu nào bị cắt; nếu cắt thì nâng `lineHeight` trong DESIGN.md và hằng số cùng lúc (UX-DR484, NFR-11)

**Given** `ThemeData` (`app_theme.dart`)
**When** dựng theme
**Then** nền `Scaffold` là `surface`; `Card` mặc định trắng, viền `outline-variant`, bo 18, bóng `level-1` (tối: không bóng); `InputDecorationTheme` filled `surface-container-low`, không viền, tiêu điểm nền trắng + viền 1.5px `primary`; `FilledButton` bo 14 có bóng `level-2`; `OutlinedButton` không còn được theme hoá như nút phụ (Story 19.2 thay mọi chỗ dùng); thang bo góc mới (DEFAULT 10, md 14, lg 18, xl 22) (UX-DR485)

**Given** golden
**When** chạy `flutter test`
**Then** mọi golden đổi do token được chụp lại (Windows trong story; Linux ở QA của epic; khoảng 86 ảnh mỗi nền tảng ở `test/presentation/**/goldens`), kèm golden mới `theme_calm_layers_light`, `theme_calm_layers_dark`, `theme_calm_layers_200` (một trang mẫu: nền, thẻ, ô nhập, chữ ba bậc, tiêu đề nhóm), `theme_picker_hero_preview`; `layout_stress_test` vẫn qua ở 320 × 200%
**And** story này **không đổi logic hay dữ liệu**: không file nào ngoài `lib/presentation/theme/`, `assets/fonts/`, `pubspec.yaml`, chỗ dùng font/token trực tiếp trong `lib/presentation/` và test thay đổi; `dart run tool/check_imports.dart` và `color_literal_scan_test` vẫn qua

### Story 19.2: Thành phần dùng chung Calm Layers

As a Thành viên,
I want nút trông ra nút, ô nhập trông ra ô nhập, và mọi bộ chọn chế độ giống nhau,
So that tôi dùng theo thói quen mà không phải đoán chỗ nào chạm được.

*Nguồn: Sprint Change Proposal 11/12/2026, quyết định 1, 4, 5, 6. UX-DR486–UX-DR491.*

**Acceptance Criteria:**

**Given** `lib/presentation/common/` (hoặc nơi spine đặt widget dùng chung)
**When** làm story
**Then** có widget dùng chung, mỗi cái đọc token từ `AppColors` / `design_tokens.dart`, không mã hex viết thẳng: `GroupedList` (+ `GroupedListSection`: tiêu đề ngoài thẻ, thẻ, hàng, đường mảnh thụt, ghi chú dưới, nút tonal trong thẻ), `DangerZone`, `SegmentedControl<T>`, `HeroCard` (biến thể Kỳ, tài sản ròng, chi tiết Giao dịch), `TonalButton`, `DangerTonalButton`, `BottomActionBar`; `text-field`, `date-time-field`, `amount-input` theo kiểu lõm qua theme và widget hiện có (UX-DR486–UX-DR491)

**Given** mọi `OutlinedButton` và chỗ dùng `button-secondary` trong `lib/` (36 chỗ đếm 11/12/2026, ví dụ `book_toolbar`, `transaction_detail`, `members_screen`, `currency_rates_section`, `template_row`, `categories_screen`, `account_detail_screen`)
**When** thay
**Then** nút phụ thành `TonalButton`, nút phá huỷ (Rời Hộ, Xoá Hộ, Xoá Tài khoản tiền, Xoá Giao dịch…) thành `DangerTonalButton`; `OutlinedButton` không còn trong `lib/presentation/` (thêm luật vào `tool/check_imports.dart` hoặc một test quét); nhãn, key, semantics, thứ tự tiêu điểm và hành động không đổi (UX-DR487, UX-DR488)
**And** nút chính tắt vẫn là nút đặc `primary` mờ 40%, vẫn nhận tiêu điểm và đọc lý do như cũ (UX-DR487)

**Given** mọi bộ chọn chế độ (S11 loại, Sổ cách xem, Tài khoản tiền · Quỹ, S16 breakdown, Ngày/Tháng/Năm, Chi/Thu ở S30)
**When** thay bằng `SegmentedControl`
**Then** cùng một kiểu: rãnh `surface-container-high` (tối `surface-container-low`) bo 14 đệm 4, núm trắng (tối `surface-container-highest`) bo 10 bóng `level-1-row` (tối không), nhãn chọn 700 `on-surface`, nhãn khác 600 `on-surface-variant`; S11 nhãn đang chọn Chi `expense-text`, Thu `income-text`; chip cam Chi/Thu ở S30 không còn; giá trị đang chọn, provider, sự kiện đổi và key test giữ nguyên; ←/→ đổi đoạn, đọc "<tên>, đã chọn, i trên n"; không đủ chỗ thì cuộn ngang và đoạn đang chọn cuộn vào tầm nhìn; núm trượt 200 ms, tắt khi giảm chuyển động; `primary-tabs` (Báo cáo · Xu hướng · Ngân sách) giữ gạch chân (UX-DR490)

**Given** `HeroCard`
**When** dựng với chủ đề bất kỳ, sáng và tối
**Then** gradient lấy từ `on-primary-fixed-variant` của bảng màu **sáng** của chủ đề (12% trắng ở góc trên cuối, gốc ở 45%, 35% đen ở cuối), viền 1px `hero-accent` 45%, bo 22, bóng `level-hero` (tối không); chữ trắng, eyebrow trắng 80%; số `currency-display` luôn có dấu; thanh tiến độ champagne có `ExcludeSemantics`; giảm độ trong suốt / tương phản cao → nền đặc gốc; test tương phản cho 11 chủ đề (UX-DR491)

**Given** test thành phần
**When** chạy
**Then** mỗi widget mới có widget test (dựng, chạm, bàn phím, semantics, 200%) và golden Windows sáng, tối, 200%: `grouped_list_light|dark|200`, `segmented_control_light|dark|200` (gồm bản cuộn ngang 320 px), `hero_card_period_light|dark`, `hero_card_sakura_light`, `buttons_calm_layers_light|dark` (chính, tắt, tonal, nguy hiểm, chữ), `text_field_filled_states_light|dark` (trống, có giá trị, tiêu điểm, lỗi); test so khối component trong DESIGN.md với hằng số (`GroupedListTokens`, `SegmentedControlTokens`, `HeroCardTokens`, `ButtonTonalTokens`…); tương phản: nhãn trên núm, nhãn đoạn khác, chữ nút tonal và nguy hiểm, chữ hero — mỗi chủ đề, sáng và tối
**And** story này **không đổi logic hay dữ liệu**; màn nào chỉ đổi nút / bộ chọn / ô nhập thì golden của màn đó chụp lại (Windows), bố cục màn đổi ở 19.3–19.5

### Story 19.3: Cài đặt, Hộ, Danh mục, Ngân sách và Thành viên theo nhóm thẻ

As a Chủ hộ hay Thành viên,
I want mọi màn cài đặt gom thành nhóm thẻ rõ ràng, và nút nguy hiểm nằm riêng,
So that tôi tìm đúng mục bằng mắt và không lỡ tay Rời Hộ hay Xoá Hộ.

*Nguồn: Sprint Change Proposal 11/12/2026, quyết định 1, 4. UX-DR486, UX-DR488, UX-DR493. Mockup calm-layers A (Cài đặt Hộ), H (Cài đặt tối), web.*

**Acceptance Criteria:**

**Given** S34 Cài đặt, S20 hub "Hộ và Cài đặt", S23 Cài đặt Hộ, S30 Danh mục (danh sách và form), S31 Mẫu, S32 Định kỳ, S33 Thùng rác, S35 Nhập, S41 Kết nối AI, màn Ngân sách (danh sách và sửa), S21 Thành viên & Lời mời, S22 Chi tiết Thành viên
**When** hiển thị ở compact, medium, expanded, sáng và tối
**Then** mỗi nhóm hiện có là một `grouped-list`: tiêu đề nhóm `group-title` 13/700 `group-title` ngoài thẻ (S34 không còn tiêu đề màu `primary`), hàng trong một thẻ trắng có đường mảnh thụt, `settings-row` tên `label-lg` 15/600 + giá trị `body-md` 500 `on-surface-variant` ở cuối hàng (xuống dòng dưới tên khi thiếu chỗ và từ 130%), mô tả `body-sm` `on-surface-muted`; thứ tự nhóm, thứ tự hàng, nhãn, key, sheet chọn, công tắc và tiêu điểm không đổi (UX-DR493)
**And** S23 Cài đặt Hộ: nhóm "Kỳ và tuần" (Ngày bắt đầu Kỳ, Ngày đầu tuần), "Ghi sổ" (Danh mục con, Chuyển số dư sang Kỳ sau — công tắc + mô tả một dòng), "Tiền tệ" (Tiền chính khoá, Tiền tệ phụ + nút tonal "+ Thêm Tiền tệ phụ" rộng hết trong thẻ) như mockup A; S30 Chi/Thu là `segmented-control`, mỗi hàng Danh mục không lặp link "Thêm Danh mục con" xuống dòng (giữ hành động ở chỗ hiện có trong menu/hàng mở) `[ASSUMPTION — chỉ đổi cách vẽ, hành động vẫn tới được bằng cùng số chạm]` (UX-DR490, UX-DR493)

**Given** S21 Thành viên & Lời mời và S34
**When** hiển thị hành động phá huỷ
**Then** Rời Hộ và Xoá Hộ (Chủ hộ) nằm trong nhóm cuối "Vùng nguy hiểm" (en "Danger zone", ARB mới `vi`, `en`) cách nhóm trên 32, mỗi hàng tên + một dòng hậu quả + `DangerTonalButton`; "Tạo Lời mời" (nút chính / thanh trên) không đứng cạnh chúng; S34 nhóm cuối "Vùng nguy hiểm" chứa Xoá tài khoản `[ASSUMPTION]`, Đăng xuất giữ ở nhóm Tài khoản; mọi hộp thoại xác nhận, bước Chủ hộ chọn người kế nhiệm và điều kiện hiện nút theo Vai trò như HV-21 (UX-DR488)
**And** từ 130% cỡ chữ nút xuống dưới chữ, căn đầu; ở 200% không cắt nhãn

**Given** expanded (≥ 840)
**When** mở các màn trên
**Then** nội dung trong cột đọc 680 căn đầu như `page-layout`; nhóm ngắn có thể đứng hai cột như mockup web `[ASSUMPTION]`; sidebar là một thẻ trắng (Story 19.5 làm sidebar, story này chỉ đặt nội dung)

**Given** test
**When** chạy
**Then** golden Windows sáng, tối, 200% cho: `settings_compact`, `settings_compact_dark`, `household_hub_compact`, `household_settings_compact` (+ `_dark`, `_200`), `members_danger_zone_compact` (+ `_200`), `categories_expense_compact` (segmented), `budget_list_compact`, `settings_expanded`; các golden settings/household/categories/budgets/templates/recurring/trash/import hiện có chụp lại; widget test: hàng Vùng nguy hiểm mở đúng hộp thoại như trước, tiêu đề nhóm là heading; `layout_stress_test` thêm S23 và S21 ở 320 × 200%; tương phản tiêu đề nhóm ≥ 5.5 mọi chủ đề
**And** `integration_test/app_test.dart` (Emulator): mở ⚙ › Cài đặt › Cài đặt Hộ → `takeScreenshot` ("calm_settings", "calm_household_settings"); ⚙ › Thành viên & Lời mời cuộn tới "Vùng nguy hiểm" → `takeScreenshot`; bật chế độ tối → Cài đặt → `takeScreenshot`; các bước cũ tìm theo key vẫn chạy
**And** story này **không đổi logic hay dữ liệu**

### Story 19.4: Trang chủ, Sổ, Chi tiết Giao dịch và Form ghi theo Calm Layers

As a Chủ hộ hoặc Người ghi,
I want Home có một con số chính nổi bật, Sổ và chi tiết Giao dịch gọn trong thẻ, form ghi có ô nhập rõ ràng,
So that tôi liếc là thấy còn bao nhiêu, ghi nhanh và sửa, xoá đúng chỗ.

*Nguồn: Sprint Change Proposal 11/12/2026, quyết định 1, 5, 6. UX-DR491, UX-DR492, UX-DR494. Mockup calm-layers B, C, D, E, H.*

**Acceptance Criteria:**

**Given** Home (compact, medium, expanded; sáng và tối)
**When** hiển thị
**Then** Period card là `HeroCard` biến thể Kỳ: eyebrow "Kỳ này · <dải> · Ngày N/M", nhãn "Còn lại", số `currency-display` trắng có dấu, thanh tiến độ Kỳ champagne (trang trí), hai chip Thu / Chi trắng có dấu, `scope-note` trắng 80%; nội dung, thứ tự phần, banner đề xuất AI và thông báo chung giữ như hiện nay; ba ô Ghi nhanh là thẻ trắng (ô Chi giữ phủ `expense` 8%/12% và viền `expense` 40%, vòng icon tròn); "Giao dịch gần đây" và "Số dư" là thẻ, tiêu đề phần `group-title` (link "Xem Sổ ›" `primary` ở cuối tiêu đề) (UX-DR494)

**Given** Sổ (mọi cách xem), S26, S27, kết quả tìm/lọc
**When** hiển thị
**Then** `view-switcher` là `segmented-control` (cuộn ngang trên compact); `summary-strip` là thẻ trắng; mỗi `day-group` là thẻ trắng bo 18 ở cả hai chế độ (không còn nền `surface-container` tối); meta hàng `on-surface-muted`; các nút ‹ › của `period-selector` và nút tìm/lọc giữ chỗ, vùng chạm 48; dòng Carry-over, Ghi chú theo ngày, lịch, tuần, tháng, tổng kết giữ nội dung (UX-DR494)

**Given** S12 Chi tiết Giao dịch, Vai trò được sửa và xoá
**When** mở
**Then** đầu màn là `HeroCard` biến thể chi tiết: ô icon Danh mục 56 (glyph trắng trên trắng 12%), "<Loại> · <Danh mục>", số tiền 34/800 trắng có dấu, ngày giờ; dưới là `grouped-list` "Thông tin" (Tài khoản tiền / Nguồn → Đích, Quỹ, Ghi chú, Tag, Người tạo, ảnh, Trả góp — đúng các trường hiện có, nhãn `on-surface-muted`, giá trị `on-surface` 600) và "Lịch sử sửa"; "Sao chép" giữ trên thanh trên; Sửa và Xoá rời thanh trên xuống `BottomActionBar` trên bottom-nav: "Xoá" `DangerTonalButton` ở đầu, "Sửa Giao dịch" `button-primary` ở cuối; Sửa mở S11 sửa như trước, Xoá mở hộp thoại xác nhận như trước, xoá xong S12 đóng và tiêu điểm tới hàng kế tiếp như trước (UX-DR492)
**And** Vai trò không được sửa/xoá (Người xem, Giao dịch chạm Quỹ riêng người khác theo EXPERIENCE §Quyền riêng tư, Người ghi tạm khoá): không có nút đó; không còn nút nào → không có thanh; nhãn đọc giữ "Sửa Giao dịch", "Xoá Giao dịch"; thứ tự tiêu điểm quay lại → tiêu đề → Sao chép → nội dung → Xoá → Sửa; expanded: hai nút ở cuối cột nội dung, Xoá trái, Sửa phải; 200%: hai nút rộng hết, Sửa trên, Xoá dưới

**Given** S11 Form Giao dịch (màn toàn phần và `record-form-panel`)
**When** ghi hoặc sửa
**Then** loại là `segmented-control` (nhãn đang chọn theo màu loại); ô số tiền, Danh mục, Tài khoản tiền, Ghi chú, Ngày giờ, trường điều kiện là ô lõm trong một thẻ, nhãn luôn hiện, tiêu điểm nền trắng + viền `primary` + quầng; thứ tự trường và việc xếp dọc (Danh mục và Tài khoản tiền không cạnh nhau) giữ như EXPERIENCE §S11 dù mockup E vẽ cạnh nhau; phím số trắng nổi, phím phép tính tonal; nút Lưu `button-primary` rộng hết kèm số tiền; "Lưu & ghi tiếp" (nếu có) là nút tonal (UX-DR489, UX-DR494)

**Given** test
**When** chạy
**Then** golden Windows chụp lại và thêm: `home_hero_compact_light|dark|200`, `home_hero_compact_sakura`, `home_expanded`, `book_day_compact` (+ `_dark`, `_200`), `book_toolbar_segmented_320`, `transaction_detail_compact` (+ `_dark`, `_200`, `_viewer`), `record_form_expense_compact` (+ `_dark`, `_200`), `record_form_panel_expanded`; widget test: S12 nút theo Vai trò, thứ tự tiêu điểm, Xoá → hộp thoại → đóng S12 như trước; tương phản chữ hero và chữ trong ô nhập ≥ 5.5 mọi chủ đề; `layout_stress_test` có Home, S12, S11 ở 320 × 200% và 840 × 200%
**And** `integration_test/app_test.dart` (Emulator): Home → `takeScreenshot` ("calm_home"); Sổ › Ngày → chạm một hàng → S12 → `takeScreenshot` ("calm_transaction_detail"); chạm "Sửa Giao dịch" → S11 → đóng; ghi một Chi bằng phím số → `takeScreenshot` ("calm_record_form"); chế độ tối Home và S12 → `takeScreenshot`; bước cũ của Story 4.17 tìm Sửa/Xoá bằng key vẫn chạy (key giữ, chỉ vị trí đổi)
**And** story này **không đổi logic hay dữ liệu**

### Story 19.5: Báo cáo, Tài khoản, bản web và rà chế độ tối

As a Thành viên dùng điện thoại hay máy tính,
I want Báo cáo, Tài khoản và bản web cùng một hệ thẻ, cả ở chế độ tối,
So that cả app nhìn như một, sạch và cao cấp, ở mọi kích thước màn.

*Nguồn: Sprint Change Proposal 11/12/2026, quyết định 1, 2, 5, 6. UX-DR491, UX-DR495, UX-DR496. Mockup calm-layers F, G, H, web.*

**Acceptance Criteria:**

**Given** Báo cáo (S16, S17, S18)
**When** hiển thị
**Then** `primary-tabs` Báo cáo · Xu hướng · Ngân sách giữ gạch chân (bộ gạch chân duy nhất của app); `period-selector`, `summary-strip` chọn Thu/Chi (Story 4.16, giữ hành vi), biểu đồ trong `chart-frame` thẻ trắng; breakdown S16 là `segmented-control`; danh sách "Chi tiết theo <tab>" là `grouped-list` (hàng mở/gập Danh mục con như cũ); Ngân sách: mỗi `budget-bar` trong thẻ; màu biểu đồ `chart-*` và icon Danh mục không đổi (UX-DR495)

**Given** S24 Tài khoản (đoạn Tài khoản tiền) và S29 (đoạn Quỹ)
**When** hiển thị
**Then** đầu S24 là `HeroCard` biến thể tài sản ròng ("Tài sản ròng", số, dòng tăng/giảm so với Kỳ trước) thay hàng tóm tắt `net-worth-chart`; chạm (Enter/Space) mở/gập biểu đồ tại chỗ như hàng tóm tắt cũ, ít hơn 3 Kỳ thì không chạm được; mỗi nhóm Tài khoản tiền là một `grouped-list`, tiêu đề nhóm có tổng ở cuối (âm `expense-text` có `−`), mỗi `account-card` là một hàng (icon trên nền tonal, tên, dòng loại `on-surface-muted`, Số dư); thu gọn/mở nhóm, nhóm "Đã ẩn", tag và điều hướng tới S26/S27 như cũ; S26, S27 đầu màn giữ `summary-card` (không thêm hero thứ hai) `[ASSUMPTION]` (UX-DR491, UX-DR495)

**Given** expanded (≥ 840) trên web
**When** mở mọi màn
**Then** `sidebar-nav` là một thẻ trắng (mục đang chọn `primary-container` như cũ), nút "+ Ghi giao dịch" là `button-primary`; nền nội dung `surface`; màn một cột giữ cột 680, Home hai cột, Book `book-table` thẻ trắng bo 18 viền `outline-variant`, `book-header-actions` "Chuyển khoản" tonal, Bộ lọc tonal; `record-form-panel` và hộp thoại bo 22 (UX-DR495)
**And** widget Android S38: nút phụ Thu và Chuyển khoản theo kiểu tonal (nền `primary` 10%, không viền), nút chính giữ; màu ghi vào kho widget theo chủ đề như cũ

**Given** chế độ tối, cả 11 chủ đề
**When** rà mọi màn đã đổi ở 19.3–19.5
**Then** nền `#111214`, thẻ `#1C1D21`, ô nhập `#26282D`, không bóng ở tầng nghỉ, hero không bóng; `contrast_test` (39 hàng tối) và test tương phản của từng thành phần qua cho 11 chủ đề; không còn token hay hằng số nào của Story 4.20 dành riêng cho tối; DESIGN O-12 đóng (UX-DR496)

**Given** test
**When** chạy
**Then** golden Windows chụp lại và thêm: `reports_category_compact` (+ `_dark`, `_200`), `reports_trend_compact`, `budget_compact`, `accounts_net_worth_hero_compact` (+ `_dark`, `_200`), `accounts_groups_compact_dark`, `shell_expanded`, `book_table_expanded` (+ `_dark`), `household_settings_expanded`; `layout_stress_test` có S16, S24 ở 320 × 200% và 840 × 200%; golden Linux của **cả epic** chụp ở bước QA của epic
**And** `integration_test/app_test.dart` (Emulator, web headless như CI): Báo cáo → `takeScreenshot` ("calm_reports"); Tài khoản → chạm hero → biểu đồ mở → `takeScreenshot` ("calm_accounts"); bản web 1280 × 800: Cài đặt Hộ, Sổ, Báo cáo → `takeScreenshot`; chế độ tối Báo cáo và Tài khoản → `takeScreenshot`; GIF của PR epic cho thấy trước/sau
**And** story này **không đổi logic hay dữ liệu**

## Epic 20: Hoàn thiện: sửa nhanh Danh mục, kết nối claude.ai và hiệu năng

Bốn việc hoàn thiện sau Đám tiệc (Epic 15) và Vàng (Epic 16), Vuong yêu cầu 12–13/12/2026 (sprint-change-proposal-2026-12-13-epic-20.md): Chủ hộ sửa Danh mục ngay từ bảng chọn Danh mục khi đang ghi (như Money Manager), S41 đưa đúng URL máy chủ MCP để claude.ai kết nối qua OAuth, và app nhanh, mượt hơn ở mọi danh sách dài. Chạy không người trông bằng `run_epic.sh 20 --batch`, sau Story 9.5; mỗi story tự đứng được, không story nào cần việc "Ask Vuong" (không deploy `prod`, không đổi Rules, Functions hay dữ liệu).

**Quyết định của Vuong (12–13/12/2026):** (1) Bảng chọn Danh mục ở S11, Mẫu, Định kỳ có nút Sửa (bút chì) cho Chủ hộ, mở S30 trên form, quay lại form giữ nguyên và bảng chọn mở lại với danh sách mới; không có ở Bộ lọc Sổ. (2) URL máy chủ MCP hiện trong app là dạng `https://mcp-<số dự án>.asia-southeast1.run.app` (đã kiểm trên `dev` 12/12/2026: OAuth của claude.ai chỉ chạy ở host riêng của function; qua `https://asia-southeast1-<project>.cloudfunctions.net/mcp` metadata OAuth mất đường dẫn `/mcp` nên `/authorize` trả 404; token cá nhân `om_pat_…` chạy ở cả hai). (3) App phải nhanh và mượt: tối ưu danh sách và việc dựng lại màn theo `docs/riverpod-guide.md`. (4) **Giữ nguyên hiệu ứng làm mờ (`BackdropFilter`) của thanh trên và thanh dưới** — đây là ràng buộc, không phải chỗ để tối ưu.

**Quy tắc chung của epic:**
- **Thứ tự và phụ thuộc:** 20.1 → 20.2 → 20.3 → 20.4. 20.2 độc lập với ba story kia. 20.4 dựa vào 20.3 (provider `accountLayout`, `accountBalances` dùng chung và bộ đệm formatter do 20.3 tạo). 20.1 và 20.4 cùng chạm bảng chọn Danh mục (`record/record_pickers.dart`), `PickerSheetFrame` và S30 (`categories/categories_screen.dart`): 20.1 làm trước; 20.4 viết lại phần dựng danh sách nhưng **phải giữ nút "Sửa Danh mục", tham số `kind` của route S30 và luồng quay lại của 20.1**, cùng các test của 20.1.
- **20.3 và 20.4 không đổi thị giác hay hành vi:** không thiết kế lại; không đổi token hay frontmatter DESIGN.md, ARB, key, semantics, thứ tự tiêu điểm, luồng, thứ tự hay nội dung danh sách. **Hiệu ứng mờ của `app_top_bar.dart`, `app_bottom_nav.dart` và `bottom_action_bar.dart` giữ đúng như hiện nay** (cùng `BackdropFilter`, độ mờ, màu phủ, vùng áp dụng). Golden hiện có **không được chụp lại** trong 20.3, 20.4 (không chạy `--update-goldens` cho golden cũ): thay đổi nào làm một golden cũ lệch thì bỏ thay đổi đó, giữ cách cũ, và ghi lại trong spec `[ASSUMPTION — Claude đề xuất: không nhận "lệch nhưng trông như nhau", vì pipeline không người không tự đánh giá được]`. Test hành vi hiện có giữ xanh; khi một danh sách thành lười, test cũ tìm hàng ngoài màn hình chỉ được đổi cách tìm (`tester.scrollUntilVisible` / `dragUntilVisible`), không đổi điều được kiểm. Key dùng trong test và `integration_test` (`ValueKey('category-row-<id>')`, `category-picker-<id>`, `category-icon-tile-<key>`, `reorder-category-<id>`, `reports-category-<id>`, `recurring-row-<id>`, `template-row-<id>`, `account-group-header-…`, …) giữ nguyên.
- **Theo `docs/riverpod-guide.md`:** số liệu đi qua sổ tính trong provider (§3), watch hẹp bằng `.select` (§4), hàng không watch provider đổi theo cả sổ (§4), danh sách lười, không `IntrinsicHeight`/`LayoutBuilder`/`TextPainter` thừa trong hàng, formatter tạo một lần mỗi ngôn ngữ (§7); mỗi provider dẫn xuất mới có unit test với `ProviderContainer` và backend sổ trong bộ nhớ, gồm cả test "thay đổi không liên quan không báo listener" (`container.listen`, đếm lần gọi) (§8). Giá trị trả về của provider dẫn xuất có `==` theo giá trị (freezed, record, hoặc lớp tự viết `==`/`hashCode`) để Riverpod không báo khi kết quả không đổi.
- **Đếm lần dựng trong widget test:** dùng hook debug của Flutter `debugOnRebuildDirtyWidget` (đếm element theo `widget.runtimeType` / key) hoặc một bộ đếm `@visibleForTesting` trong `build`, đặt lại trước mỗi bước; không dùng `debugPrintRebuildDirtyWidgets` (chỉ in ra). Kiểm "dựng lười" bằng số widget tìm thấy: với danh sách 200 mục, `find.byKey`/`find.byType` đếm được ít hơn hẳn 200 (ví dụ < 60 ở 390 × 844) và mục cuối chỉ xuất hiện sau khi cuộn.
- **Không thêm package mới** `[ASSUMPTION]`; không đổi `LedgerStore`, `LedgerWriter`, Firestore, Rules, Functions, mô hình dữ liệu; `domain/` chỉ đổi ở bộ đệm formatter (20.3) và `==` của kiểu trả về.
- **Đo tay, không bắt buộc (không là AC, pipeline không chạy):** Vuong hoặc Claude chạy bản `flutter run --profile --flavor dev` trên máy ảo Android, xem DevTools › Performance (thời gian build và raster mỗi frame, số frame > 16 ms) khi cuộn Sổ › Ngày ba tháng, mở Home, cuộn Danh mục S30 và bộ chọn icon, cuộn Báo cáo › Danh mục — trước 20.3 và sau 20.4; ghi kết quả vào retrospective của epic.

**FRs:** FR-12 (sửa Danh mục từ bảng chọn), FR-58 (URL máy chủ cho claude.ai); FR-7, FR-14, FR-16, FR-17, FR-24, FR-25, FR-26 chỉ về hiệu năng, không đổi hành vi · **NFR:** NFR-5 (Hộ 5.000 Giao dịch/năm vẫn mượt), NFR-11 · **Kiến trúc:** AD-26 (origin `*.run.app`, không đổi); không AD mới · **UX-DR:** UX-DR503–UX-DR507; component `picker-sheet` (thêm nút Sửa ở biến thể Danh mục), `grouped-list`, `button-tonal`; không component mới · **Money Manager parity:** 20.1 theo Money Manager Android 4.13.3 (bảng chọn Danh mục khi ghi có biểu tượng bút chì mở cài đặt Danh mục); 20.2–20.4 không áp dụng (MCP chỉ có ở OurMoney; hiệu năng không đổi hành vi)

### Story 20.1: Nút Sửa Danh mục trong bảng chọn Danh mục

As a Chủ hộ đang ghi một khoản Chi hay Thu,
I want mở màn Danh mục ngay từ bảng chọn Danh mục rồi quay lại form như cũ,
So that thiếu hay sai Danh mục nào thì sửa luôn, không phải bỏ dở Giao dịch đang ghi.

*Nguồn: Sprint Change Proposal 13/12/2026, quyết định 1. UX-DR503, UX-DR504. Money Manager Android 4.13.3: bảng chọn Danh mục khi ghi có biểu tượng bút chì mở cài đặt Danh mục.*

**Acceptance Criteria:**

**Given** Chủ hộ (Vai trò có quyền `HouseholdPermission.manageAccountsAndCategories`, đúng điều kiện `canManage` của S30) mở bảng chọn Danh mục (`showCategoryPicker`, `CategoryPickerSheet`) từ S11 (ô Danh mục của Chi/Thu và ô "Danh mục phí" của Chuyển khoản; cả màn toàn phần lẫn `record-form-panel`; cả khi sheet tự mở sau khi gõ xong số tiền), từ S31 Form Mẫu hoặc S32 Form Giao dịch định kỳ
**When** sheet hiện
**Then** hàng tiêu đề của sheet có nút icon `Symbols.edit_rounded` ngay trước nút "Đóng" (cùng hàng, cùng cỡ chữ của theme, vùng chạm ≥ 48 × 48), tooltip và nhãn đọc "Sửa Danh mục" (en "Edit categories"; ARB mới ở `app_vi.arb`, `app_en.arb`), key `ValueKey('category-picker-edit')`; nút có ở mọi trạng thái của sheet: lưới, danh sách (cỡ chữ từ `categoryGridMaxTextScale`), đang tìm, đang mở Danh mục con, trống (cạnh nút "Mở Danh mục" sẵn có) (UX-DR503, FR-12)
**And** `PickerSheetFrame` nhận thêm hành động phụ trước "Đóng" (ví dụ tham số `extraActions`) mà mọi bảng chọn khác giữ nguyên như cũ; `showCategoryPicker` nhận một tham số tuỳ chọn mới (ví dụ `onEditCategories`) — không truyền thì không có nút
**And** Người ghi, Người xem và Người ghi tạm khoá không thấy nút (ẩn, không mờ) (FR-5)
**And** bảng chọn Danh mục mở từ chỗ khác — sửa hàng loạt ở Sổ (`book/book_selection.dart`), Ngân sách (`budgets/budget_tab.dart`), S50 Form Đám tiệc (`events/event_form_screen.dart`), sửa đề xuất AI (`proposals/proposal_edit_sheet.dart`) — và trường Danh mục trong Bộ lọc Sổ **không** có nút `[ASSUMPTION — Vuong chỉ nêu S11, Mẫu, Định kỳ và loại trừ Bộ lọc Sổ; các chỗ còn lại giữ như cũ]`

**Given** Chủ hộ chạm "Sửa Danh mục" trong bảng chọn Danh mục loại Chi (hay Thu)
**When** nút được chạm
**Then** sheet đóng và S30 (`AppRoutes.categories`, `/household/categories`, `AppDestination.categories`) được **đẩy** lên trên form bằng `push` (không `go`), mở sẵn đoạn Chi (hay Thu) của `segmented-control` theo loại của bảng chọn (Danh mục phí → Chi): route nhận tham số truy vấn mới `kind` (giá trị wire của `CategoryKind`, `expense` | `income`; thiếu hoặc lạ → Chi như nay, nên ⚙ › Danh mục không đổi), `CategoriesBody` nhận `initialKind`; trong S30 mọi việc chạy như khi mở từ ⚙ (tạo, sửa, đổi icon, ẩn, bỏ ẩn, xoá, sắp xếp, tạo Danh mục con), kể cả khi mất mạng (ghi qua `LedgerWriter` như nay) (UX-DR504)
**And** form bên dưới giữ nguyên mọi trạng thái: loại, số tiền và biểu thức đang gõ, Danh mục đang chọn, Tài khoản tiền, Ghi chú, Tag, Ảnh đã chọn, Đám tiệc, Ngày giờ, trường điều kiện đang mở (Trả góp, Tỷ giá, Phí, Số tiền đích), Mẫu đang dùng, chế độ sửa Giao dịch; S11 không đóng, không lưu nháp mới, không hỏi "Bỏ thay đổi?" (UX-DR504)
**And** compact/medium: S30 là màn con của hub như hiện nay (toàn màn, nút quay lại, không bottom-nav); expanded: form là `record-form-panel` (hộp thoại), S30 mở bằng đúng đường đã chạy của nút "Mở Danh mục" (đẩy route lên trên, hộp thoại form vẫn còn bên dưới) `[ASSUMPTION — app chưa có S30 dạng hộp thoại; dùng đường đẩy route sẵn có thay vì vẽ một S30 mới trong hộp thoại]`; Back hệ thống, nút quay lại và Esc trên web đều quay về form

**Given** Chủ hộ ở S30 mở từ bảng chọn
**When** quay lại form
**Then** bảng chọn Danh mục cùng loại **tự mở lại**, dựng từ ảnh chụp sổ hiện tại (đọc lại `ledgerStoreProvider` sau khi quay về, không dùng `snapshot` cũ đã truyền vào lần mở trước): Danh mục mới tạo, đổi tên, đổi icon, ẩn, bỏ ẩn, sắp xếp lại hiện đúng; nếu Danh mục đang chọn của form vừa bị ẩn hoặc xoá thì form xử lý như khi việc đó đến từ máy khác (hành vi hiện có, không thêm luật mới) (UX-DR504)
**And** nếu trong lúc ở S30 có **đúng một** Danh mục mới của loại đó được tạo (so tập id Danh mục của loại đó trong sổ trước khi đẩy S30 và sau khi quay về, chỉ tính id chưa từng có, và Danh mục đó chọn được theo `pickableCategories`) thì form lấy luôn Danh mục đó và bảng chọn mở lại với nó đã được chọn (dấu chọn); đóng bảng chọn vẫn giữ lựa chọn đó; không có hoặc có từ hai Danh mục mới trở lên thì không tự chọn gì, Danh mục đang chọn trước đó giữ nguyên `[ASSUMPTION — Claude đề xuất, Vuong chưa chốt]` (UX-DR504)
**And** sau khi chọn ở bảng chọn mở lại, tiêu điểm theo quy tắc sẵn có của lần mở đó (lần tự mở sau khi gõ số tiền: tới trường bắt buộc còn trống kế tiếp hoặc Lưu; lần mở tay: về ô Danh mục); bảng chọn tự mở lại không tính là lần "tự mở" thứ hai của Story 4.17
**And** S30 mở bằng ⚙ › Danh mục (không qua bảng chọn) không đổi gì: không tự quay về form nào, đoạn mặc định vẫn là Chi

**Given** test
**When** chạy
**Then** widget test: (a) Chủ hộ thấy nút ở cả năm trạng thái của sheet, Người ghi và Người xem không thấy; bốn chỗ gọi khác không có nút; (b) chạm nút → route `/household/categories?kind=income` được đẩy (GoRouter của test), S30 mở đúng đoạn Thu; (c) quay lại → bảng chọn mở lại, có Danh mục vừa tạo trong bộ nhớ (`MemoryLedgerWriter`), và số tiền, Ghi chú, Tài khoản tiền, Ngày giờ, Tag của form còn nguyên; (d) đúng một Danh mục mới → form chọn sẵn nó; hai Danh mục mới hoặc không có → không tự chọn; (e) expanded: `record-form-panel` còn và giữ trạng thái sau khi quay lại; (f) S31 và S32 có cùng hành vi; (g) Danh mục phí mở S30 đoạn Chi; test route: `kind` thiếu, sai, `expense`, `income`
**And** golden Windows mới: `category_picker_owner_edit_compact` (+ `_dark`, `_200`), `category_picker_editor_compact` (không có nút); golden hiện có của bảng chọn Danh mục ở góc nhìn Chủ hộ chụp lại có chủ đích (thêm nút), liệt kê trong spec; Linux ở bước QA của epic
**And** `integration_test` (Emulator, web như CI; Android theo AGENTS.md): Chủ hộ mở S11 Chi, gõ số tiền → bảng chọn tự mở → `takeScreenshot` ("category_picker_edit_button") → chạm "Sửa Danh mục" → S30 đoạn Chi → "Tạo Danh mục" tên "Cà phê sáng" → Lưu → quay lại → bảng chọn mở lại, "Cà phê sáng" đã chọn → `takeScreenshot` ("category_picker_after_edit") → đóng bảng chọn → Lưu → Sổ có Giao dịch Danh mục "Cà phê sáng"; tìm hàng S30 bằng `ValueKey('category-row-<id>')` như các bước cũ

### Story 20.2: URL máy chủ MCP dạng run.app cho claude.ai ở S41

As a Thành viên dùng Claude trên web hoặc điện thoại,
I want app đưa đúng địa chỉ máy chủ để dán vào connector của claude.ai,
So that tôi kết nối được qua đăng nhập và Cho phép, không gặp lỗi 404.

*Nguồn: Sprint Change Proposal 13/12/2026, quyết định 2. UX-DR505. Vuong kiểm trên `dev` ngày 12/12/2026.*

**Acceptance Criteria:**

**Given** `mcpServerUrlFor` trong `lib/domain/integrations/ai_connections.dart`
**When** tính địa chỉ máy chủ MCP
**Then** hàm nhận số dự án Firebase (project number) và trả `https://mcp-<số dự án>.asia-southeast1.run.app` (không đường dẫn, không `/` cuối); hằng số mới `devFirebaseProjectNumber = '1082539481188'` và `prodFirebaseProjectNumber = '1029321711137'` thay cho `devFirebaseProjectId` / `prodFirebaseProjectId` (bỏ hai hằng số cũ nếu không còn chỗ dùng); provider `mcpServerUrl` (`lib/presentation/settings/ai_connections_providers.dart`) chọn theo flavor như nay; chú thích `[ASSUMPTION: the cloudfunctions.net form …]` bị bỏ, thay bằng một câu nêu lý do bằng tiếng Anh thường: OAuth của claude.ai chỉ chạy ở host riêng của function (đã kiểm 12/12/2026), qua `cloudfunctions.net` metadata mất đường dẫn `/mcp` nên `/authorize` trả 404, token cá nhân chạy ở cả hai (FR-58, AD-26)
**And** `test/domain/integrations/ai_connections_test.dart`: URL `dev` đúng `https://mcp-1082539481188.asia-southeast1.run.app`, `prod` đúng `https://mcp-1029321711137.asia-southeast1.run.app`; test canh lệch: hai hằng số bằng `messagingSenderId` của mọi `FirebaseOptions` trong `lib/services/impl/firebase/firebase_options_dev.dart` và `firebase_options_prod.dart` (số dự án và sender id là một), để đổi dự án mà quên hằng số thì test đỏ; `claudeCodeCommand` và `claudeDesktopConfig` có URL mới

**Given** S41 Kết nối AI, Hộ đã bật kết nối AI
**When** Thành viên (mọi Vai trò được kết nối như nay) mở S41
**Then** `token-reveal` sau khi tạo mã hiện lệnh Claude Code và cấu hình Claude Desktop với URL dạng `run.app` của môi trường đang chạy (UX-DR505)
**And** S41 có thêm nhóm `grouped-list` **"Kết nối từ claude.ai"** (en "Connect from claude.ai"), sau nhóm danh sách kết nối: một hàng "Địa chỉ máy chủ" hiện URL (chữ chọn được, không cắt, xuống dòng ở 200%) và nút tonal "Sao chép" (sao chép vào clipboard, snackbar "Đã sao chép địa chỉ"); ghi chú dưới thẻ: "Trên claude.ai (bản web): Customize › Connectors › Add custom connector, dán địa chỉ này, đăng nhập OurMoney rồi chọn Cho phép. App Claude trên điện thoại dùng connector đã thêm trên web. Tài khoản Claude của tổ chức (Team, Enterprise) có thể bị quản trị viên tắt connector tự thêm; khi đó dùng tài khoản Claude cá nhân."; mọi chuỗi qua ARB `vi`, `en`; Hộ chưa bật kết nối AI → nhóm không hiện `[ASSUMPTION — vị trí, câu chữ và điều kiện hiện của nhóm do Claude đề xuất]` (UX-DR505)
**And** không đổi Functions, Rules, OAuth, `config/app.web_origin` hay luồng S43; story không cần deploy nào ngoài CD web `dev` thường lệ sau merge

**Given** `docs/mcp.md`
**When** cập nhật
**Then** mục "Server URL" ghi dạng `https://mcp-<project number>.asia-southeast1.run.app` với số `dev` 1082539481188 và `prod` 1029321711137 (bằng `messagingSenderId` trong `firebase_options_<flavor>.dart`), kèm một câu: dạng `https://asia-southeast1-<project>.cloudfunctions.net/mcp` chỉ dùng được với token cá nhân, không dùng được cho OAuth của claude.ai (metadata mất `/mcp`, `/authorize` 404); ví dụ Claude Code và Claude Desktop dùng URL `prod` dạng `run.app`; mục "Connect from claude.ai (OAuth)" bước 1 ghi đường đi claude.ai web → Customize → Connectors → Add custom connector, dán URL dạng `run.app` (bỏ chữ "or `cloudfunctions.net`"), nói tài khoản tổ chức (Team/Enterprise) có thể bị quản trị viên tắt custom connector nên dùng tài khoản cá nhân, và app Claude trên điện thoại dùng connector đã thêm trên web

**Given** test
**When** chạy
**Then** widget test S41: nhóm "Kết nối từ claude.ai" hiện khi bật, ẩn khi tắt; "Sao chép" đưa đúng URL vào clipboard (mock `SystemChannels.platform`); `token-reveal` chứa URL `run.app`; nhãn đọc của hàng URL đọc đủ địa chỉ; golden Windows mới `ai_connections_claude_ai_compact` (+ `_dark`, `_200`); golden S41 hiện có chụp lại có chủ đích (thêm nhóm), liệt kê trong spec
**And** `integration_test` (Emulator, `FLAVOR=dev`): Chủ hộ ⚙ › Cài đặt › Kết nối AI → bật kết nối AI → nhóm "Kết nối từ claude.ai" hiện `https://mcp-1082539481188.asia-southeast1.run.app` → `takeScreenshot` ("ai_connections_claude_ai")
**And** kiểm tay, không bắt buộc, không chặn story: sau CD `dev`, Vuong thêm connector trên claude.ai bằng URL `dev` hiện trong app, cho phép ở S43, hỏi đọc sổ; ghi kết quả vào retrospective

### Story 20.3: Sổ, Trang chủ, Tài khoản: dòng nhẹ, số liệu tính sẵn

As a Thành viên có sổ nhiều năm,
I want Sổ, Trang chủ và Tài khoản cuộn và cập nhật mượt,
So that ghi xong một khoản là thấy ngay, không giật hay chờ.

*Nguồn: Sprint Change Proposal 13/12/2026, quyết định 3, 4. UX-DR506, UX-DR507. Phát hiện số 1–4, 7–9, 11 của bản rà soát hiệu năng (đọc mã ngày 12/12/2026; số dòng có thể lệch, kiểm lại trước khi sửa). Áp quy tắc chung của epic: không đổi thị giác, golden cũ không chụp lại, giữ hiệu ứng mờ.*

**Acceptance Criteria:**

**Given** `formatMoney` / `formatSignedMoney` (`lib/domain/money/money_format.dart`, nay tạo `NumberFormat.decimalPattern` mỗi lần gọi) và các hàm ngày `lib/domain/period/day_format.dart` (nay tạo `DateFormat` mỗi lần gọi)
**When** định dạng số tiền và ngày
**Then** mỗi formatter tạo một lần cho mỗi `AppLanguage` (và mỗi mẫu) rồi dùng lại (bảng `static final` hoặc tương đương, vẫn là Dart thuần trong `domain/`); chuỗi kết quả giống hệt trước (test hiện có của `money_format`, `day_format` giữ xanh, thêm vài ca vi/en, số âm, tiền tệ có thập phân, vàng nếu Story 16.x đã thêm); test mới: hai lần gọi cùng ngôn ngữ dùng cùng một đối tượng formatter (hàm `@visibleForTesting`); chỗ khác trong `lib/presentation/` tạo `NumberFormat`/`DateFormat` trong `build` của hàng (tìm bằng `rg "NumberFormat\(|DateFormat\("`) cũng dùng bản đã lưu (UX-DR506)

**Given** `TransactionRow` (`lib/presentation/book/transaction_row.dart`, nay mỗi hàng watch 8–10 provider gồm cả `bookSnapshotProvider`, `pendingIdsProvider`, `memberNamesProvider`, `fundOwnerNamesProvider`, `ledgerScopeProvider`, và tự dựng `BookLabels`) ở mọi nơi dùng nó: Sổ › Ngày, kết quả tìm và lọc, "Giao dịch gần đây" ở Home, S26, S27, tab Chi phí của S49
**When** dựng hàng
**Then** hàng không watch `bookSnapshotProvider`, `ledgerStateProvider`, `memberNamesProvider`, `fundOwnerNamesProvider` hay cả `pendingIdsProvider`; `BookLabels` (hoặc phần tra tên của nó) dựng **một lần** cho cả danh sách — qua một provider dẫn xuất (tra tên Danh mục, Tài khoản tiền, Quỹ, Thành viên; có `==` theo giá trị để một lần sửa không đổi tên nào thì không báo) hoặc do danh sách dựng rồi truyền xuống qua constructor — rồi truyền vào hàng; trạng thái riêng của hàng watch bằng `.select` theo id: chờ đồng bộ `pendingIdsProvider.select((ids) => ids.contains(id))` (giữ đúng `isEntryPending`), `uid` của `ledgerScopeProvider` bằng `.select`, chọn nhiều và `syncReviewProvider` như nay (UX-DR506, riverpod-guide §4)
**And** hàng ở S33 Thùng rác (`trash/trash_screen.dart`, nay mỗi hàng watch `bookSnapshotProvider`, `memberNamesProvider`, `fundOwnerNamesProvider`) theo cùng cách

**Given** danh sách Sổ › Ngày (và kết quả tìm/lọc) gom theo `day-group`
**When** một Giao dịch đổi (sửa ghi chú, số tiền), một id đổi trạng thái chờ đồng bộ, hoặc dữ liệu không liên quan tới hàng đổi (luồng tên Thành viên phát lại cùng giá trị, đổi cài đặt Hộ không ảnh hưởng nhãn)
**Then** chỉ phần hiển thị thay đổi được dựng lại: danh sách ngoài cùng chỉ dựng lại khi danh sách ngày đổi (thêm/bớt ngày, đổi khoảng, đổi bộ lọc); mỗi khối ngày lấy Giao dịch của ngày mình qua provider (ví dụ family theo ngày, kết quả so sánh được bằng `==`), nên sửa một Giao dịch không dựng lại hàng của ngày khác; `findChildIndexCallback` dùng bảng key → index như `book_screen.dart` (UX-DR506)
**And** đo chữ trong hàng (`_textWidth`, `_amountWidth`, nay 3–4 lần `TextPainter.layout()` mỗi lần dựng, bên trong một `LayoutBuilder`) dùng bộ đệm có giới hạn (ví dụ LRU 512 mục, khoá theo chuỗi, kiểu chữ, `TextScaler`, hướng chữ; xoá khi font hay cỡ chữ đổi), nên cùng một chuỗi không đo lại; kết quả bố cục **giống hệt** (golden Sổ, Home, S26, S27, S49 không đổi)

**Given** khối `day-group` (`book/day_group.dart`: `ClipRRect` khử răng cưa bao cả khối, bóng `level-1` hai lớp)
**When** tối ưu
**Then** bỏ được lớp clip cả khối nếu giữ đúng hình (ví dụ nền hover/chọn của hàng đầu và cuối tự bo góc, hoặc `Clip.hardEdge` khi golden không đổi); bóng giữ đúng token `level-1` của DESIGN.md (không đổi token); nếu không cách nào giữ nguyên golden `day_group*`, `book_day_compact*` thì giữ mã cũ và ghi vào spec

**Given** Home (`home/home_body.dart`, nay watch cả `ledgerStateProvider` rồi chạy `accountLayout` và `incomeExpenseTotals` trong `build`), S24 (`accounts/money_accounts_screen.dart`, nay chạy `accountLayout`, `netWorthTrend` và `snapshot.accounts.any(...)` trong `build`) và S26 (`accounts/account_detail_screen.dart`, nay chạy `accountDays` / `accountMonths` / `accountYears` trong `build`)
**When** dựng màn
**Then** số liệu đến từ provider dẫn xuất, mỗi provider một giá trị (riverpod-guide §3): `accountLayout` (theo ảnh chụp sổ và Tiền chính; dùng chung cho Home, S24 và — ở Story 20.4 — bảng chọn Tài khoản tiền), `accountBalances`, tổng Thu/Chi của Kỳ ở Home, `netWorthTrend` (biểu đồ tài sản ròng là một `ConsumerWidget` riêng watch provider của nó, `CustomPaint` bọc `RepaintBoundary`), bảng "xoá được không" của nhóm Tài khoản tiền, và family cho S26 khoá theo `(accountId, chế độ Ngày/Tháng/Năm, khoảng)` (record hoặc freezed có `==`); màn chỉ watch provider đó (và `.select` cờ đang tải), không watch cả `ledgerStateProvider`; giá trị y như hàm thuần trả về trước đây (UX-DR506)

**Given** test
**When** chạy
**Then** unit test mỗi provider mới (`ProviderContainer`, backend sổ trong bộ nhớ): giá trị bằng hàm thuần; **sửa ghi chú** một Giao dịch không báo listener của `accountLayout`, `accountBalances`, tổng Kỳ Home, `netWorthTrend`; sửa số tiền thì báo đúng một lần; Giao dịch ngoài Kỳ không báo tổng Kỳ (đếm bằng `container.listen`)
**And** widget test đếm lần dựng (quy tắc chung của epic): Sổ › Ngày ba khối ngày × 10 hàng — sửa ghi chú một Giao dịch ở ngày A: hàng của ngày B, C dựng lại 0 lần, tổng số `TransactionRow` dựng lại ≤ số hàng của ngày A; một id đổi trạng thái chờ đồng bộ: đúng 1 hàng dựng lại; luồng tên Thành viên phát lại cùng giá trị: 0 hàng; Home: sửa ghi chú không dựng lại thẻ Số dư và Period card; S33: sửa một Giao dịch trong thùng rác không dựng lại hàng khác
**And** golden hiện có không đổi; `flutter test`, `flutter analyze`, `dart run tool/check_imports.dart` xanh; `integration_test` hiện có (Sổ, Home, S26, S12 sửa và xoá) vẫn chạy; thêm một bước: Sổ › Ngày → sửa ghi chú một Giao dịch → quay lại → hàng hiện ghi chú mới, hàng ngày khác còn nguyên → `takeScreenshot` ("book_after_edit_perf")
**And** hiệu ứng mờ của thanh trên, thanh dưới và `bottom-action-bar` không đổi (UX-DR507)

### Story 20.4: Danh sách dài dựng lười: Danh mục, bảng chọn, Báo cáo, bảng Sổ

As a Thành viên có nhiều Danh mục, Mẫu và Giao dịch,
I want mọi danh sách dài mở và cuộn ngay,
So that chọn Danh mục, xem Báo cáo hay quản lý Mẫu không bao giờ khựng.

*Nguồn: Sprint Change Proposal 13/12/2026, quyết định 3, 4. UX-DR506, UX-DR507. Phát hiện số 5, 6, 10, 12–17 của bản rà soát hiệu năng (đọc mã ngày 12/12/2026; số dòng có thể lệch, kiểm lại trước khi sửa). Cần Story 20.3 (provider `accountLayout`, `accountBalances`, bộ đệm formatter) và giữ nguyên phần của Story 20.1. Áp quy tắc chung của epic.*

**Acceptance Criteria:**

**Given** `PickerSheetFrame` (`record/record_pickers.dart`, nay luôn bọc nội dung trong `SingleChildScrollView`)
**When** một bảng chọn có danh sách dài
**Then** khung cho phép nội dung tự cuộn lười (ví dụ tham số nhận sliver hoặc builder, vẫn dùng `scrollController` của `DraggableScrollableSheet` để kéo sheet lên); bảng chọn ngắn giữ cách cũ; hàng tiêu đề giữ nút "Sửa Danh mục" của Story 20.1 và "Đóng" (UX-DR503, UX-DR506)
**And** bảng chọn Danh mục: lưới cha, danh sách ở cỡ chữ lớn, kết quả tìm và danh sách Danh mục con dựng lười (ví dụ `SliverGrid.builder` / `SliverList.builder`); key `category-picker-<id>`, `category-picker-back`, `category-picker-only`, `category-picker-search`, `category-picker-edit` giữ nguyên
**And** bảng chọn Tài khoản tiền (`AccountPickerSheet`): dùng provider `accountLayout`, `accountBalances` của Story 20.3 thay vì tính hai lần trong `build`; danh sách dựng lười

**Given** bộ chọn icon Danh mục (`categories/category_icon_picker.dart`, mở từ S30 › form Danh mục: nay mỗi nhóm một `GridView.count(shrinkWrap: true)` trong `SingleChildScrollView`, khoảng 160 ô mỗi ô có `FocusRing`, `Opacity`, `Material`, `InkWell`; gõ tìm thì `setState` dựng lại cả sheet)
**When** mở và gõ tìm
**Then** nội dung là một `CustomScrollView`: mỗi nhóm một tiêu đề (sliver) và một `SliverGrid.builder`; chỉ ô trong tầm nhìn được dựng; ô tìm lọc sau khi ngừng gõ 200 ms `[ASSUMPTION]` và chỉ dựng lại phần lưới (ví dụ `ValueListenableBuilder`), không dựng lại cả sheet; key `category-icon-tile-<key>`, `category-icon-none`, `category-icon-search`, thứ tự nhóm và ô, nhãn đọc giữ nguyên (UX-DR506)
**And** `DuotoneIcon` (`common/category_icon.dart`): lớp phụ không bọc `Opacity` mà đưa độ trong (`CategoryIconTokens.duotoneLayerOpacity`) vào màu vẽ, nếu golden icon Danh mục không đổi; không thì giữ cách cũ
**And** `FocusRing` (`theme/focus_ring.dart`): lúc nghỉ nhẹ hơn — một bộ nghe chế độ tô sáng dùng chung thay vì mỗi ô một listener, `OverlayPortal` chỉ hiện vòng khi có tiêu điểm; hành vi tiêu điểm, vòng tiêu điểm và golden không đổi

**Given** S30 Danh mục (`categories/categories_screen.dart`, nay `SingleChildScrollView` + `Column` trên mọi Danh mục; chế độ Sắp xếp có `ReorderableListView(shrinkWrap: true)` lồng trong danh sách)
**When** hiển thị và sắp xếp
**Then** danh sách là một danh sách lười (ví dụ `CustomScrollView` + `SliverList.builder` trên các hàng đã trải phẳng: tiêu đề đoạn, Danh mục cha, Danh mục con thụt, nhóm "Đã ẩn (N)"), `segmented-control` Chi/Thu, nút "Tạo Danh mục", "Sắp xếp" và trạng thái trống ở vị trí cũ; `initialKind` và luồng quay lại của Story 20.1 giữ nguyên; chế độ Sắp xếp: danh sách cha là `ReorderableListView.builder` (hoặc `SliverReorderableList`), không danh sách `shrinkWrap` nào lồng trong danh sách cuộn khác; danh sách con của một cha (thường ít) được để không lười `[ASSUMPTION]`; luật chỉ sắp Danh mục con trong cha của nó, nút Lên/Xuống, key `reorder-category-<id>`, `categories-reorder-done` giữ nguyên (UX-DR506)

**Given** Báo cáo (`reports/reports_screen.dart`, `category_breakdown_list.dart`, `share_list.dart`, `fund_flow_list.dart`: nay dựng mọi hàng ngay, mỗi hàng một `GlobalKey` để cuộn tới khi chạm biểu đồ, có `FocusRing`, `LayoutBuilder` + `FittedBox`)
**When** xem breakdown
**Then** danh sách "Chi tiết theo <tab>" dựng lười trong cuộn của màn (sliver); bỏ `GlobalKey` mỗi hàng: chạm một phần biểu đồ vẫn cuộn hàng đó vào tầm nhìn và tô/tiêu điểm như cũ, bằng cách tính theo chỉ số (ví dụ cuộn tới vị trí ước theo chỉ số rồi `Scrollable.ensureVisible` khi hàng đã dựng); `LayoutBuilder` + `FittedBox` mỗi hàng chỉ bỏ nếu golden không đổi; `CustomPaint` của `category_chart.dart` và `trend_tab.dart` bọc `RepaintBoundary`; mở/gập Danh mục con, key `reports-category-<id>`, `reports-trend-…` giữ nguyên (UX-DR506)

**Given** S32 Định kỳ (`recurring/recurring_screen.dart`: `upcomingOccurrences` chạy trong `build`, danh sách dựng ngay), S31 Mẫu (`templates/templates_screen.dart`) và Ngân sách (`budgets/budget_tab.dart`)
**When** hiển thị
**Then** `upcomingOccurrences` và số liệu Ngân sách (dòng tiến độ, Danh mục chưa đặt) đến từ provider dẫn xuất có unit test; ba danh sách dựng lười; key `recurring-row-<id>`, `recurring-skip-…`, `recurring-edit-occurrence-…`, `template-row-<id>`, `templates-create`, nút và thứ tự giữ nguyên

**Given** S14 bảng Sổ trên expanded (`book/book_table.dart`: mỗi hàng hai `IntrinsicHeight` lồng nhau và một `SingleChildScrollView` ngang riêng đồng bộ qua `LinkedScrollGroup`; `findChildIndexCallback` quét cả bảng key mỗi lần)
**When** cuộn dọc và ngang
**Then** `findChildIndexCallback` tra bảng key → index O(1) như `book_screen.dart`; mỗi hàng còn nhiều nhất một phép đo chiều cao nội tại (bỏ `IntrinsicHeight` thừa); ưu tiên một thanh cuộn ngang chung cho cả bảng nếu giữ được cột chọn và cột số tiền ghim mà không thêm package, nếu không thì giữ `LinkedScrollGroup` `[ASSUMPTION]`; hàng nhiều dòng (tag, `event-chip`) vẫn cao theo nội dung; thanh cuộn, đầu bảng ghim, chọn nhiều, phím tắt (Story 11.5) và golden `book_table_expanded*` không đổi

**Given** các chỗ nhỏ: `IntrinsicHeight`/`IntrinsicWidth` ở `book/book_calendar.dart`, `book/book_filter_bar.dart`, `home/template_row.dart`, `home/quick_record.dart`, `common/primary_tabs.dart`, `amount/amount_keypad.dart`
**When** rà
**Then** bỏ chỗ nào bỏ được mà golden và test không đổi (ví dụ chiều cao tính từ token); chỗ nào cần giữ thì để chú thích một dòng vì sao

**Given** test
**When** chạy
**Then** widget test dựng lười (quy tắc chung của epic), mỗi cái với 200 mục ở 390 × 844: bảng chọn Danh mục (200 Danh mục cha), bảng chọn Tài khoản tiền, bộ chọn icon (đếm `category-icon-tile-*` đã dựng < tổng), S30 (200 Danh mục, cả chế độ Sắp xếp), Báo cáo › Danh mục (200 hàng; chạm phần cuối của biểu đồ → hàng cuối vào tầm nhìn), S32, S31, Ngân sách — số mục dựng ít hơn hẳn 200, mục cuối tới được bằng cuộn và chạm được; bộ chọn icon: gõ 5 ký tự trong 200 ms → lưới lọc đúng 1 lần, tiêu đề sheet không dựng lại; S14: test đơn vị bảng key → index sau khi thêm, xoá, sắp lại hàng
**And** unit test provider mới (Định kỳ, Ngân sách) gồm test thay đổi không liên quan không báo listener; test của Story 20.1 (nút Sửa, `kind`, quay lại, chọn sẵn) giữ xanh
**And** golden hiện có không đổi; `flutter test`, `flutter analyze`, `dart run tool/check_imports.dart` xanh; `integration_test` hiện có (S30, bảng chọn S11, Báo cáo, S14 trên web 1280 × 800) vẫn chạy; thêm một bước: S30 cuộn tới Danh mục cuối → `takeScreenshot` ("categories_scrolled_end") → mở hàng đó bằng `ValueKey('category-row-<id>')` → quay lại
**And** hiệu ứng mờ của thanh trên, thanh dưới và `bottom-action-bar` không đổi (UX-DR507)

## Epic 21: Ăn uống — nền móng, hồ sơ, Thực phẩm, nhập Excel và Hôm nay

Module **Ăn uống** thay file Excel kế hoạch ăn uống của gia đình chủ sản phẩm: hồ sơ và mục tiêu kcal từng người (đúng công thức file Excel), danh sách Thực phẩm, thực đơn theo người, ngày và bữa, đánh dấu đã ăn, và nhập chính file đó để dùng ngay. Yêu cầu của chủ sản phẩm, 13/12/2026 (sprint-change-proposal-2026-12-13-nutrition.md). Chỉ có ở OurMoney, không theo Money Manager. Chạy ngay sau Epic 16, trước Story 9.5 và Epic 20.

**Quyết định của Vuong (13/12/2026):** (1) ba epic Ăn uống chạy ngay sau Epic 16, trước Story 9.5 và Epic 20; (2) thực đơn AI đi qua MCP + claude.ai (Epic 23), app không gọi mô hình AI, không API key; (3) cả Hộ thấy thực đơn, kcal, mục tiêu và cân nặng của mọi người; quyền sửa theo Vai trò; dữ liệu sức khoẻ có bước đồng ý riêng khi bật module và khi lập hồ sơ; Analytics, log, báo lỗi không mang tên món, cân nặng, kcal hay ghi chú. "Gia đình" là Hộ sẵn có (Lời mời link/mã, Vai trò, đăng nhập nhiều máy): "sửa" = Chủ hộ, Người ghi; "chỉ xem" = Người xem, Người ghi tạm khoá. Không có hệ thống mời thứ hai. (4) **Bổ sung 13/12/2026:** Người xem (và Người ghi tạm khoá [ASSUMPTION]) tự ghi được trên hồ sơ gắn với chính mình: trạng thái và lượng món, món phát sinh, lần cân (Q-NUT-2); người rời Hộ, bị xoá khỏi Hộ hoặc xoá tài khoản thì hồ sơ gắn với họ bị xoá hẳn (Q-NUT-6).

**FRs:** FR-72, FR-73, FR-74, FR-75, FR-78 · **UJ:** UJ-8 (bước 1–3) · **CR:** CR-12 · **NFR:** NFR riêng của Ăn uống (PRD §4.19), NFR-1, NFR-2, NFR-11 · **Kiến trúc:** AD-1, AD-5, AD-6, AD-7, AD-11, AD-12, AD-15, AD-21, AD-24, AD-25, AD-35 · **UX-DR:** UX-DR510–UX-DR519, UX-DR524, UX-DR525, UX-DR527–UX-DR530; component `meals-today-card`, `intake-card`, `intake-status-tag`, `meal-item-row`, `food-row`, `primary-tabs`, `grouped-list`, `segmented-control`, `budget-bar`, `empty-state`, `pending-pill`, `danger-zone`

**Quy tắc chung của epic (áp cho cả Epic 22, 23):** dữ liệu Ăn uống **không** đi qua `LedgerStore` hay `LedgerWriter`; mọi lần ghi đi từ use case qua `NutritionWriter`, mọi màn đọc `NutritionStore` qua provider dẫn xuất (`@riverpod` codegen, `.select`, danh sách lười, formatter tạo một lần, biểu đồ trong `RepaintBoundary` — docs/riverpod-guide.md); Firestore chỉ ở `lib/data/`; mọi con số suy ra là hàm thuần trong `lib/domain/nutrition/` có unit test, không lưu (AD-11, AD-35); số Ăn uống là `double` (không phải tiền), làm tròn khi hiển thị; Analytics, log, báo lỗi, `audit_log` không mang tên món, Thực phẩm, lượng, kcal, cân nặng, chỉ số cơ thể, ghi chú hay tên hồ sơ, và `toString` của entity che các trường đó (AD-15); chuỗi chỉ qua ARB `vi`/`en`, icon `Symbols.*_rounded`; mỗi màn có bố cục compact, medium và expanded (EXPERIENCE §Ăn uống › Cỡ màn); mỗi story có unit test, widget test, golden (Windows; Linux ở bước QA của epic) cho component và màn mới, test Rules cho mọi rule mới, test Functions cho mọi Command mới, và bước `integration_test` trên Firebase Emulator với `takeScreenshot` ở các bước đáng xem; **chỉ dùng dữ liệu giả** — file Excel thật của gia đình không bao giờ được mở, chép, đọc hay ghi log trong story nào; fixture `.xlsx` sinh bằng script với tên "Người A", "Người B" và số bịa. **Giao diện (Calm Layers):** widget của Story 19.2 — `GroupedList`, `TonalButton`, `DangerZone` + `DangerTonalButton`, `SegmentedControl`, ô nhập lõm; không `hero-card` trong module; không token màu hay chữ mới (DESIGN § Ăn uống). Không story nào cần dịch vụ trả phí mới, secret mới hay thao tác trên `prod`.

### Story 21.1: Lõi dữ liệu và công thức Ăn uống

As a nhà phát triển,
I want entity và mọi công thức Ăn uống là mã Dart thuần có test,
So that mọi màn sau tính kcal, mục tiêu và trạng thái giống hệt file Excel của gia đình.

**Acceptance Criteria:**

**Given** `lib/domain/nutrition/`
**When** dựng entity
**Then** có entity freezed `NutritionFood` (`name`, `shortName?`, `unit`, `gramsPerUnit`, `kcalPer100g`, `proteinPer100g`, `carbPer100g`, `fatPer100g`, `group`, `portionG?`, `favorite`, `sortOrder?`, `shopping` sealed `cook | readyMade`, `note?`, `importBatchId?`), `NutritionProfile` (`displayName`, `membershipId?`, `sex` `male | female`, `age`, `heightCm`, `startWeightKg`, `activity` `sedentary | light | moderate | active | veryActive` với hệ số 1.2 / 1.375 / 1.55 / 1.725 / 1.9, `planStartOn`, `goalWeightKg`, `planWeeks`, `minKcalOverride?`, `tolerancePct`, `proteinGPerKg`, `fatPct`, `consentId`), `MealPlanItem` (`profileId`, `occurredOn`, `meal` `breakfast | lunch | snack | dinner`, `foodId`, `quantity`, `status` `open | eaten | skipped`, `unplanned`, `cooking?`, `note?`, `sortOrder?`, `origin` `manual | import | ai`, `proposalId?`, `importBatchId?`), `WeightEntry`, `ShoppingTick` (`rangeKey`, `foodId`, `bought`) và `NutritionSettings` (`enabled`, `consentId?`, `aiEnabled`); đều có các trường AD-12 như entity sổ (AD-35)
**And** `toString` của mọi entity trên không chứa tên, tên ngắn, cách nấu, ghi chú, số lượng, kcal, dinh dưỡng, cân nặng, chiều cao, tuổi, giới tính hay `displayName`; có test giữ quy tắc (AD-15)
**And** `lib/domain/` không import Firebase (`tool/check_imports.dart` qua)

**Given** hàm thuần `energyPlan(profile)` trả `EnergyPlan`
**When** tính
**Then** đúng công thức PRD FR-73: mức tối thiểu = `minKcalOverride` hoặc 1200 (Nữ) / 1500 (Nam); BMR = 10·kg + 6,25·cm − 5·tuổi + 5 (Nam) / −161 (Nữ) với kg = cân bắt đầu; TDEE = BMR × hệ số; BMI = kg / m² và nhãn (< 18,5 Thiếu cân, < 23 Bình thường, < 25 Thừa cân, < 30 Béo phì độ I, còn lại Béo phì độ II); BMI ở cân mục tiêu; số kg cần giảm; tổng thâm hụt = max(0, kg) × 7700; số ngày = tuần × 7; ngày dự kiến = ngày bắt đầu + số ngày; thâm hụt/ngày (0 khi số ngày 0), /tuần; tốc độ kg/tuần; calo theo kế hoạch = TDEE − thâm hụt/ngày; ★ mục tiêu ngày = max(calo theo kế hoạch, mức tối thiểu); mục tiêu tuần = ★ × 7 [ASSUMPTION — Q-NUT-1]; thâm hụt áp dụng = max(0, TDEE − ★); số tuần nếu ăn đúng = tổng / (áp dụng × 7) hoặc "không giảm được" khi áp dụng = 0; số tuần tối thiểu = làm tròn lên (kg / min(1, cân × 1%)); protein g = g/kg × cân; chất béo g = ★ × % / 9; carb g = max(0, (★ − P·4 − F·9) / 4); đánh giá là enum theo đúng thứ tự năm nhánh của FR-73 (mục tiêu ≥ hiện tại; dưới mức an toàn kèm số tuần thực tế; thâm hụt > 1000; giảm > 1%/tuần kèm số tuần tối thiểu; hợp lý)
**And** hồ sơ có mục tiêu ≥ cân bắt đầu: tổng thâm hụt 0, ★ = max(TDEE, mức tối thiểu), không có ngày dự kiến [ASSUMPTION]

**Given** hàm thuần `itemNutrients(item, food)`, `dayTotals(items, foods, profileId, day)`, `dayStatus(actualKcal, plan)`, `planWeightOn(plan, profile, day)`, `planWeekOf(profile, day)`
**When** tính
**Then** gram = số lượng × gram mỗi đơn vị (đơn vị g → 1); kcal, P, C, F = giá trị /100 g × gram / 100; tổng **kế hoạch** = mọi món còn sống trừ món phát sinh, tổng **thực tế** = mọi món còn sống trừ món Không ăn (FR-75); `dayStatus`: 0 → Chưa có dữ liệu; > TDEE → Vượt TDEE; > ★ × (1 + dung sai) → Vượt mục tiêu; < mức tối thiểu → Quá ít; còn lại → Đạt mục tiêu; cân kế hoạch ngày d = cân bắt đầu − min(max(0, d − ngày bắt đầu) × thâm hụt áp dụng, tổng) / 7700 (FR-77); tuần kế hoạch thứ n bắt đầu ngày bắt đầu + 7(n − 1)
**And** món trỏ tới Thực phẩm đã xoá mềm vẫn tính; món của hồ sơ đã xoá không tính

**Given** `test/fixtures/nutrition/energy_plan_vectors.json`
**When** chạy unit test
**Then** file có ít nhất 12 vector bịa (Nam/Nữ, năm mức vận động, chạm mức tối thiểu, mục tiêu ≥ hiện tại, số tuần 0 và 1, thâm hụt > 1000, giảm > 1%/tuần, `minKcalOverride`, ngày trước/sau ngày bắt đầu, sau ngày dự kiến) với đầu vào và mọi đầu ra mong đợi tính tay từ công thức (ghi cách tính trong trường `note` của vector); test Dart đọc file và so mọi trường với sai số 1e-6; file sẽ được bản TypeScript của Story 23.1 dùng lại (AD-35)

**Given** `test/fixtures/nutrition/generate_sample.py` (Python chuẩn, không phụ thuộc, như `test/fixtures/money_manager/generate_sample.py`)
**When** chạy
**Then** sinh tất định `test/fixtures/nutrition/nutrition_family_sample.xlsx` đúng cấu trúc ở `docs/nutrition-excel-format.md`: sheet "✏️ Thực phẩm" (khoảng 30 Thực phẩm bịa đủ tám nhóm, cả đơn vị g và đơn vị khác, ⭐, Đi chợ Có/Không/trống), hai cặp sheet "✏️ Thực đơn Người A" / "✏️ Hồ sơ Người A" và "… Người B" (14 ngày thực đơn bịa, đủ bốn bữa, đủ bốn trạng thái, có cách nấu; hồ sơ bịa và 6 lần cân), cùng các dòng lỗi có chủ đích (món không có trong Thực phẩm, số lượng chữ, bữa lạ, ngày sai) ở một biến thể `nutrition_family_errors.xlsx`; cả script và hai file được commit, không chứa tên hay số liệu thật

### Story 21.2: Kho Ăn uống, đồng bộ và Rules

As a Thành viên,
I want dữ liệu Ăn uống ghi được khi mất mạng, đồng bộ sang máy người khác và được bảo vệ bằng Rules,
So that cả nhà cùng dùng một thực đơn mà không ai vượt quyền.

**Acceptance Criteria:**

**Given** port `NutritionWriter` và `NutritionRepository` trong `domain/nutrition/`, adapter Firestore trong `data/firestore/nutrition/` và adapter bộ nhớ trong `data/memory/`
**When** tạo, sửa, xoá mềm, khôi phục một Thực phẩm, hồ sơ, món, lần cân hoặc dấu "Đã mua", kể cả lúc mất mạng
**Then** adapter là nơi duy nhất dựng DTO cho năm collection `nutrition_foods`, `nutrition_profiles`, `nutrition_plan_items`, `nutrition_weights`, `nutrition_shopping_ticks` (mỗi collection một DTO, giữ trường lạ), ghi đủ trường AD-12 (`write_op`, `edited_at`, `updated_by`, `schema_version`, `write_id`, `created_by`, `created_at`, `server_updated_at`), chia batch theo AD-12; ID UUID v7, trừ dấu "Đã mua" UUID v5 `(hid, "nutrition:tick:" + range_key + ":" + food_id)` (AD-7, AD-35)
**And** không có outbox, Lịch sử sửa hay bản ghi đi kèm; lần ghi bị từ chối khi app đang mở trả `Failure` để màn hiện snackbar "Không lưu được"; trạng thái chờ lấy từ `hasPendingWrites` [ASSUMPTION]

**Given** `NutritionStore` (`@Riverpod(keepAlive: true)`, một mỗi Hộ)
**When** `settings/nutrition.enabled` là true
**Then** store nghe năm collection bằng listener delta `server_updated_at ≥ mốc` (mốc riêng mỗi collection, chỉ đẩy từ snapshot `!isFromCache && !hasPendingWrites`, khử trùng `(id, server_updated_at)`, đối soát định kỳ) như AD-21, nhận bản lạc quan, tải toàn bộ dữ liệu Ăn uống (không cửa sổ); module tắt, đổi Hộ hoặc rời Hộ → huỷ listener
**And** contract test chung trên `memory/` và Firestore Emulator: "ghi món offline → hiện ngay trong store", "máy B thấy dấu Đã mua của máy A", "sửa có `edited_at` cũ hơn bị bỏ", "xoá hồ sơ → món của hồ sơ ẩn khi đọc", "khôi phục trong 30 ngày"

**Given** `settings/nutrition` và `recordConsent`
**When** dựng phần máy chủ
**Then** `recordConsent` nhận thêm mục đích `nutrition` (Chủ hộ của Hộ đó) và `nutrition_profile` (Chủ hộ hoặc Người ghi; trường `subject_profile_id`, `subject_is_self`), ghi `consents/{id}` như AD-24 và trả `consent_id`; test Functions trên Emulator cho từng mục đích, vai trò sai, thiếu trường; `audit_log` không mang tên hay số liệu (AD-24, CR-12)

**Given** `firestore.rules`
**When** chạy `test/rules/` trên Emulator
**Then** có test cho từng điều kiện: Thành viên còn hiệu lực đọc năm collection và `settings/nutrition`; Chủ hộ, Người ghi tạo, sửa, xoá, khôi phục được năm collection; người ngoài Hộ, Thành viên đã rời bị từ chối; **tự ghi của Người xem và Người ghi tạm khoá** (Q-NUT-2, AD-35) — được: `update` `status` và `quantity` của món thuộc hồ sơ có `membership_id` là của mình, `create` món phát sinh (`unplanned: true`, `status: eaten`, `origin: manual`) cho hồ sơ đó, `delete`/`restore` món phát sinh của mình, `create`/`update`/`delete`/`restore` lần cân của hồ sơ đó; bị từ chối: món hay lần cân của hồ sơ người khác, món của hồ sơ không gắn ai, hồ sơ gắn membership cũ của chính họ (đã rời rồi vào lại), đổi `food_id`, `occurred_on`, `meal`, `cooking`, `note`, `profile_id` trên món của mình, tạo món kế hoạch (`unplanned: false`), xoá món kế hoạch, mọi ghi vào `nutrition_profiles` (kể cả hồ sơ của mình), `nutrition_foods`, `nutrition_shopping_ticks`, `settings/nutrition`; Người xem không gắn hồ sơ nào bị từ chối mọi ghi; sai kiểu, quá độ dài, enum lạ, số ngoài khoảng của AD-35, `unplanned == true` mà `status != 'eaten'`, `profile_id`/`food_id` không phải chuỗi ≤ 36, thiếu hoặc đổi trường bất biến, `server_updated_at != request.time` bị từ chối; tạo `nutrition_profiles` thiếu `consent_id` hoặc trỏ tới `consents` không tồn tại bị từ chối; `settings/nutrition` chỉ Chủ hộ ghi, `enabled: true` cần `consent_id` tồn tại (AD-6, AD-12, AD-35)

**Given** `deleteHousehold`
**When** chạy test Command sẵn có trên Emulator
**Then** test có thêm assert rằng năm collection Ăn uống và `settings/nutrition` của Hộ bị xoá cứng cùng cây Hộ (AD-5, AD-35)

### Story 21.3: Bật Ăn uống cho Hộ, đồng ý và lối vào

As a Chủ hộ,
I want bật Ăn uống cho cả Hộ sau khi đọc rõ dữ liệu sức khoẻ sẽ được lưu và ai thấy,
So that cả nhà dùng module một cách có đồng ý, còn Hộ không cần thì không thấy gì.

**Acceptance Criteria:**

**Given** Hộ chưa bật Ăn uống
**When** Chủ hộ mở hub "Hộ và Cài đặt" (compact/medium: nút ⚙; expanded: mục sidebar)
**Then** có mục "Ăn uống" (icon `Symbols.restaurant_rounded`) ngay sau Đám tiệc, mở S70; Người ghi, Người xem không thấy mục này khi module tắt (FR-72, UX-DR510) [ASSUMPTION: UX-Q36]

**Given** S70 của Chủ hộ
**When** bật "Bật Ăn uống cho Hộ" lần đầu
**Then** màn đồng ý "Dữ liệu sức khoẻ của gia đình" nêu: loại dữ liệu (cân nặng, chiều cao, tuổi, giới tính, mức vận động, thực đơn), mọi Thành viên của Hộ thấy, chỉ lập hồ sơ cho người đã đồng ý (trẻ em: cha mẹ/người giám hộ), tắt và xoá được, liên kết chính sách bảo mật; "Đồng ý và bật" gọi `recordConsent` (`nutrition`) rồi ghi `settings/nutrition` `{enabled: true, consent_id}`; "Để sau" giữ tắt; mất mạng → nút tắt kèm "Cần mạng để bật Ăn uống" (FR-72, CR-12, UX-DR525) [ASSUMPTION: câu chữ]
**And** tắt rồi bật lại không hỏi lại nếu phiên bản văn bản không đổi; tắt chỉ ẩn lối vào ở mọi máy trong ≤ 5 giây khi có mạng, không xoá dữ liệu

**Given** Hộ đã bật Ăn uống
**When** bất kỳ Thành viên nào mở mục "Ăn uống"
**Then** khung module: thanh trên quay lại + "Ăn uống" + ⋮ (Thực phẩm · Nhập từ Excel · Cài đặt Ăn uống; Người xem, Người ghi tạm khoá không có Nhập từ Excel); `primary-tabs` **Hôm nay · Đi chợ · Cá nhân**, route `/household/meals`, `/household/meals/shopping`, `/household/meals/me`, `/household/meals/settings`; màn con của hub, không bottom-nav; tab nhớ trong phiên (UX-DR511) [ASSUMPTION: UX-Q37]
**And** ở story này ba tab hiện `empty-state` ("Bắt đầu với Ăn uống" với "Nhập từ Excel" và "Thêm người" — hai nút mở màn của Story 21.4, 21.6, ẩn với người chỉ xem); S70 với người khác Chủ hộ là chỉ đọc

**Given** S70
**When** mở trên compact, medium (Galaxy Fold mở, 673 dp), expanded (1280 dp) và ở 320 px chữ 200%
**Then** bố cục `GroupedList` + `settings-row`, không tràn (`layout_stress_test`); golden Windows `nutrition_settings_compact`, `nutrition_consent_compact` (+ `_dark`, `_200`), `nutrition_shell_expanded`
**And** `integration_test` (Emulator): Chủ hộ bật Ăn uống qua màn đồng ý → module mở ở tab Hôm nay trống → `takeScreenshot` ("meals_consent", "meals_empty"); Người ghi trên máy thứ hai thấy mục hub xuất hiện

### Story 21.4: Hồ sơ ăn uống và mục tiêu

As a Chủ hộ hoặc Người ghi,
I want lập hồ sơ cho mình và người nhà rồi thấy ngay mục tiêu kcal và đánh giá kế hoạch,
So that cả nhà có cùng con số với file Excel mà không phải tự tính.

**Acceptance Criteria:**

**Given** module bật, Chủ hộ hoặc Người ghi chạm "Thêm người" (trạng thái trống, tab Cá nhân hoặc S70)
**When** điền S66: Tên hiển thị, Gắn với (Thành viên chưa có hồ sơ hoặc "Không dùng app"), Giới tính, Tuổi, Chiều cao, Cân nặng bắt đầu, Mức vận động, Ngày bắt đầu, Cân nặng mục tiêu, Thời gian (tuần), Mức calo tối thiểu (để trống = mặc định), Dung sai, Protein g/kg, Chất béo %, đánh dấu ô đồng ý rồi Lưu
**Then** app gọi `recordConsent` (`nutrition_profile`) rồi ghi hồ sơ mang `consent_id` qua `NutritionWriter`; ô đồng ý bắt buộc, chữ đổi theo chính mình / người khác / "Tôi là cha mẹ hoặc người giám hộ và đồng ý"; mất mạng → "Cần mạng để lập hồ sơ"; giá trị ngoài khoảng của AD-35, Hộ đã có 10 hồ sơ, Thành viên đã có hồ sơ báo lỗi tại chỗ (FR-73, CR-12, UX-DR518) [ASSUMPTION: giới hạn]
**And** khi gõ, một `intake-card` xem trước ★ mục tiêu ngày và câu Đánh giá cập nhật theo `energyPlan`

**Given** một hồ sơ đã có
**When** sửa ở S66 (kể cả offline), chọn "Bắt đầu chặng mới từ lần cân gần nhất" (hộp xác nhận; chỉ khi đã có lần cân — Story 22.3), hoặc xoá mềm hồ sơ (`DangerZone`, Hoàn tác, khôi phục ở S70 trong 30 ngày)
**Then** sửa ghi qua `NutritionWriter` và mọi máy thấy mục tiêu mới; Người xem, Người ghi tạm khoá không có nút sửa hồ sơ, kể cả hồ sơ của mình [ASSUMPTION — Q-NUT-2 chỉ mở trạng thái món, lượng, món phát sinh và cân]; chặng mới đặt ngày bắt đầu và cân bắt đầu theo lần cân mới nhất; hồ sơ đã xoá ẩn khỏi mọi tab cùng món của nó (FR-73) [ASSUMPTION]

**Given** tab Cá nhân (S65)
**When** chọn một người
**Then** thẻ **Mục tiêu**: ★ "Mục tiêu mỗi ngày" (chữ lớn), mục tiêu tuần, TDEE, BMR, BMI + nhãn, protein / chất béo / carb (g), thâm hụt/ngày và /tuần, tốc độ, ngày dự kiến đạt, số tuần nếu ăn đúng ("Không giảm được" khi 0), số tuần tối thiểu, dòng Đánh giá (icon `check_circle` hoặc `warning` + câu), chú thích "Công cụ ước tính, không thay thế tư vấn y tế."; nút "Sửa hồ sơ" chỉ với Chủ hộ, Người ghi; các thẻ Cân nặng, Thâm hụt, Bảng 7 tuần hiện `empty-state` cho tới Epic 22 (FR-73, UX-DR519, UX-DR529)
**And** expanded: hai cột; số theo UX-DR528

**Given** một Thành viên mở module lần đầu khi có hồ sơ gắn với mình do người khác lập
**When** module mở
**Then** sheet một lần "Hồ sơ ăn uống của bạn do <người lập> lập. Cả Hộ thấy cân nặng và thực đơn của bạn." + "Đã hiểu" + "Xem hồ sơ"; nhớ theo máy [ASSUMPTION]

**Given** test
**When** chạy
**Then** unit test provider dẫn xuất mục tiêu (dùng `energyPlan`, không tính trong `build`), widget test S66 (bắt buộc đồng ý, lỗi khoảng, cần mạng, Người xem không có nút), golden Windows `nutrition_profile_form_compact` (+ `_200`), `nutrition_targets_compact` (+ `_dark`), `nutrition_targets_expanded`
**And** `integration_test` (Emulator): lập hồ sơ cho chính mình và cho một người "Không dùng app" → tab Cá nhân hiện mục tiêu → `takeScreenshot` ("meals_profile_form", "meals_targets")

### Story 21.5: Danh mục Thực phẩm

As a Chủ hộ hoặc Người ghi,
I want quản lý danh sách Thực phẩm của nhà mình với dinh dưỡng trên 100 g và đơn vị quen dùng,
So that lên thực đơn và tính kcal nhanh mà không tra lại.

**Acceptance Criteria:**

**Given** ⋮ › Thực phẩm (S64), route `/household/meals/foods`
**When** mở
**Then** danh sách lười `food-row` trong `GroupedList` theo nhóm (thứ tự `sort_order` rồi tên), mỗi hàng: tên, "1 bát = 150 g · 174 kcal/100 g · P 3 g", ⭐; ô tìm (không phân biệt dấu và hoa thường), `filter-chip` nhóm và "⭐ Hay ăn"; trống → `empty-state` kèm "Thêm Thực phẩm" và "Nhập từ Excel" (FR-74, UX-DR517)
**And** expanded: bảng có cột Tên, Đơn vị, g/đơn vị, Kcal, P, C, F, Nhóm, ⭐, sắp xếp theo tiêu đề cột

**Given** Chủ hộ hoặc Người ghi
**When** tạo hoặc sửa một Thực phẩm: Tên, Tên ngắn, Đơn vị (gợi ý danh sách FR-74 + gõ), Gram mỗi đơn vị (ẩn và bằng 1 khi đơn vị g), Kcal/Protein/Carb/Chất béo trên 100 g, Nhóm (tám nhóm gợi ý + nhóm đã dùng + gõ), Khẩu phần gợi ý, ⭐, Cách mua (Tự nấu – cần mua / Mua sẵn – ăn ngoài), Ghi chú
**Then** ghi qua `NutritionWriter`, chạy offline (`pending-pill`); dòng phụ "Khẩu phần: N kcal" tính bằng hàm thuần; tên trống, trùng tên (không phân biệt hoa thường và dấu cách thừa) với Thực phẩm còn sống, số ngoài khoảng báo `field-error` (FR-74, AD-35)

**Given** một Thực phẩm đang được dùng trong thực đơn
**When** xoá (Hoàn tác 5 giây)
**Then** xoá mềm; món cũ vẫn tính kcal và hiện "<tên> (đã xoá)"; bộ chọn món không còn nó; "Thực phẩm đã xoá" khôi phục được trong 30 ngày
**And** Người xem, Người ghi tạm khoá chỉ xem, không có nút tạo, sửa, xoá

**Given** test
**When** chạy
**Then** unit test tìm không dấu, kiểm trùng, kcal khẩu phần; widget test form (đơn vị g ẩn gram); golden Windows `nutrition_foods_compact` (+ `_dark`, `_200`), `nutrition_foods_expanded`, `nutrition_food_form_compact`; bước `integration_test` tạo một Thực phẩm và `takeScreenshot` ("meals_foods")

### Story 21.6: Nhập file Excel của gia đình

As a Chủ hộ hoặc Người ghi,
I want nhập file Excel kế hoạch ăn uống đang dùng, ghép từng người trong file với hồ sơ trong app,
So that cả nhà dùng ngay dữ liệu đang có mà không gõ lại.

**Acceptance Criteria:**

**Given** `docs/nutrition-excel-format.md` (chỉ mô tả cấu trúc) và hàm thuần `parseNutritionWorkbook` trong `lib/domain/import_export/` dùng `xlsx_reader` sẵn có
**When** đọc một `.xlsx`
**Then** tìm sheet Thực phẩm theo tên chứa "Thực phẩm", sheet người theo mẫu `^\s*(✏️\s*)?Thực đơn\s+(.+)$` và `^\s*(✏️\s*)?Hồ sơ\s+(.+)$` (tên người là phần sau, ghép cặp theo tên đã chuẩn hoá), **không** có tên người nào trong code; đọc hàng tiêu đề 3 và chỉ các cột nhập tay theo tiêu đề (không theo vị trí cứng khi tiêu đề có), ô công thức dùng giá trị đã lưu chỉ để đối chiếu, không nhập; trạng thái "✔ …" → eaten, "✖ …" → skipped, "➕ …" → unplanned + eaten, trống → open, giá trị lạ → open kèm cảnh báo; bữa "Bữa sáng/trưa/phụ/tối" → enum, lạ → lỗi dòng; món không có trong sheet Thực phẩm hay trong Thực phẩm của Hộ → lỗi dòng; "Đi chợ?" Không → `ready_made`, Có/trống → `cook` [ASSUMPTION — Q-NUT-3]; hồ sơ đọc nhãn cột B, giá trị cột C ở hàng 3–49, nhật ký cân hàng 55–254 (FR-78)
**And** unit test trên `test/fixtures/nutrition/nutrition_family_sample.xlsx` và `nutrition_family_errors.xlsx` (Story 21.1): đủ số dòng, mọi lỗi có sheet, hàng và lý do; file có sheet đổi tên người khác vẫn đọc được

**Given** ⋮ › Nhập từ Excel (S69), có mạng
**When** chọn file
**Then** bước **Ghép người**: mỗi người tìm thấy một hàng "tên trong file → Hồ sơ có sẵn · Hồ sơ mới gắn với <Thành viên chưa có hồ sơ> · Hồ sơ mới không gắn ai · Bỏ qua người này"; hồ sơ mới cần ô đồng ý như Story 21.4 (gọi `recordConsent` khi nhập); bước **Xem trước** (bố cục và trạng thái của S35): Thực phẩm mới / đã có / khác số liệu (lựa chọn "Giữ bản trong app" mặc định hoặc "Cập nhật theo file") [ASSUMPTION — Q-NUT-4], món mới / đã có theo người, số lần cân, trường hồ sơ đọc được, danh sách lỗi; không ghi gì tới khi chạm "Nhập N dòng" (FR-78, UX-DR524)

**Given** người dùng xác nhận
**When** nhập
**Then** mọi bản ghi mang `import_batch_id` và `origin: import`, ID UUID v5 theo AD-35 (Thực phẩm theo tên chuẩn hoá; món theo hồ sơ + ngày + bữa + Thực phẩm + thứ tự; lần cân theo hồ sơ + ngày + thứ tự; hồ sơ mới theo tên sheet), chỉ-cho-tạo, chia batch theo AD-12; mất mạng giữa chừng → chạy tiếp được, không trùng; xong hiện số đã nhập và "Hoàn tác lần nhập" (AD-25)
**And** nhập lại cùng file → xem trước "N dòng đã có, bỏ qua", không tạo trùng; bản trong app không bị đè (trừ Thực phẩm khi chọn "Cập nhật theo file")

**Given** một lần nhập
**When** chạm "Hoàn tác lần nhập" (cuối luồng hoặc S70 › Lần nhập)
**Then** mọi bản ghi lần đó tạo ra bị xoá mềm theo `import_batch_id` (dùng bộ máy hoàn tác của Story 9.4 cho `NutritionWriter`); cập nhật Thực phẩm đã ghi đè không hoàn tác [ASSUMPTION]
**And** Người xem, Người ghi tạm khoá không có lối nhập; mất mạng → "Cần mạng để nhập file"

**Given** test
**When** chạy
**Then** widget test ghép người (hồ sơ mới cần đồng ý), xem trước, lỗi; golden Windows `nutrition_import_mapping_compact`, `nutrition_import_preview_compact` (+ `_200`), `nutrition_import_preview_expanded`
**And** `integration_test` (Emulator, file mẫu giả): nhập `nutrition_family_errors.xlsx` thấy lỗi → nhập `nutrition_family_sample.xlsx`, ghép "Người A" với hồ sơ của mình, "Người B" với hồ sơ mới không gắn ai → nhập lại không trùng → hoàn tác; `takeScreenshot` ("meals_import_mapping", "meals_import_preview", "meals_import_done")

### Story 21.7: Hôm nay — thực đơn cả nhà và từng người

As a Thành viên,
I want mở app là thấy hôm nay (hay mai, hay ngày bất kỳ) cả nhà ăn gì, mỗi người bao nhiêu kcal so với mục tiêu,
So that không phải mở file Excel để biết bữa tới nấu gì.

**Acceptance Criteria:**

**Given** tab Hôm nay (S61) có hồ sơ và thực đơn
**When** mở
**Then** đầu tab: bộ chọn ngày (‹ › quanh "Hôm nay, T7 13/12", chạm mở lịch) và `SegmentedControl` **Cả nhà · <từng người>** (quá 4 người: chip cuộn); `intake-card` mỗi người: "thực tế / ★ kcal" với `budget-bar` (vượt dùng `overFill` + "Vượt N kcal"), "Protein x / y g", `intake-status-tag` theo `dayStatus`, dòng tuần "Tuần n: tổng thực tế từ đầu tuần / mục tiêu tuần"; ngày tương lai ghi "Kế hoạch" và dùng tổng kế hoạch (FR-75, UX-DR512, UX-DR514)
**And** bốn khối `GroupedList` Bữa sáng · Bữa trưa · Bữa phụ · Bữa tối (tiêu đề ngoài thẻ kèm kcal của bữa), mỗi món một `meal-item-row` (icon trạng thái, tên ngắn + (cách nấu), lượng "1,5 phần" / "200 g" / "½ quả", kcal; Không ăn gạch; Phát sinh `row-tag`); Cả nhà gộp món cùng Thực phẩm và cách nấu trong cùng bữa một dòng "· 2 người · 3 phần" có phần từng người; bữa trống "Chưa có món"; ngày trống `empty-state` "Chưa có thực đơn cho ngày này" (UX-DR513)

**Given** provider dẫn xuất cho S61
**When** dựng
**Then** tổng ngày, trạng thái, nhóm theo bữa, gộp Cả nhà tính trong provider (`.select` theo ngày và người), không trong `build`; danh sách lười; formatter tạo một lần; unit test provider với dữ liệu bộ nhớ
**And** với 4 hồ sơ, 35.000 món, 500 Thực phẩm (dữ liệu sinh trong test) đổi ngày dựng lại ≤ 1 giây trên máy test (NFR riêng) [ASSUMPTION]

**Given** Home, module bật và có ít nhất một hồ sơ
**When** mở Home
**Then** `meals-today-card` "Hôm nay ăn gì" ngay sau Period card: bữa kế tiếp theo giờ (trước 10:00 sáng, trước 14:00 trưa, trước 17:00 phụ, còn lại tối) và tên món (tối đa hai dòng), mỗi người một dòng "1.250 / 1.600 kcal" + `intake-status-tag` (quá 4: "+N người"); chạm mở S61; module tắt hoặc chưa có hồ sơ → không có thẻ (UX-DR530) [ASSUMPTION — UX-Q38]

**Given** compact, medium (Galaxy Fold mở, iPad dọc), expanded (iPad ngang, máy tính) và 320 px chữ 200%
**When** mở S61 và Home
**Then** compact: một cột, thẻ người cuộn ngang; medium: lưới 2 cột thẻ người; expanded: hai cột (thẻ người + tuần 360 | bữa); không tràn (`layout_stress_test`); semantics đọc "Đã ăn", "Không ăn", "Chưa đánh dấu" cho icon (UX-DR528)
**And** golden Windows `meals_today_family_compact` (+ `_dark`, `_200`), `meals_today_person_compact`, `meals_today_medium`, `meals_today_expanded`, `home_meals_card_compact`; `integration_test` (Emulator, dữ liệu nhập từ file mẫu giả): Home → thẻ → S61 Cả nhà → đổi sang ngày mai → một người; `takeScreenshot` ("meals_home_card", "meals_today_family", "meals_today_person")

### Story 21.8: Đánh dấu đã ăn, đổi lượng và thêm món

As a Chủ hộ hoặc Người ghi,
I want chạm một món để đánh dấu đã ăn hay không ăn, đổi lượng, hoặc thêm món ngoài kế hoạch, cho mình hay cho cả nhà,
So that số kcal thực tế luôn đúng với những gì cả nhà đã ăn.

**Acceptance Criteria:**

**Given** S61, Chủ hộ hoặc Người ghi (với mọi món), hoặc Người xem / Người ghi tạm khoá (chỉ với món của hồ sơ gắn với mình)
**When** chạm icon trạng thái của một món
**Then** vòng đổi Chưa đánh dấu → Đã ăn → Không ăn → Chưa đánh dấu, ghi ngay qua `NutritionWriter` (offline được, `pending-pill`), thẻ người cập nhật; dòng gộp Cả nhà chạm icon mở danh sách từng người thay vì đổi hết [ASSUMPTION]; với Người xem, Người ghi tạm khoá, icon món của người khác tắt kèm chú thích "Chỉ sửa được món của bạn", và tắt kèm "Chỉ xem" khi họ không gắn hồ sơ nào (FR-75, UX-DR527; Vuong chốt 13/12/2026, Q-NUT-2)

**Given** chạm thân một món
**When** S62 mở (`bottom-sheet`; expanded: hộp thoại 480)
**Then** có `SegmentedControl` Chưa đánh dấu · Đã ăn · Không ăn (món phát sinh: ẩn), ô lượng − / + (bước 0,5; đơn vị g bước 10; > 0, ≤ 10000) kèm "≈ 150 g · 248 kcal · 46 g protein", "Đổi món" (bộ chọn Thực phẩm), Cách nấu, Ghi chú, `DangerTonalButton` "Xoá món" (Hoàn tác 5 giây); thay đổi lưu khi đóng sheet [ASSUMPTION] (FR-75, UX-DR515)

**Given** nút + (Chủ hộ, Người ghi; Người xem và Người ghi tạm khoá có hồ sơ gắn với mình chỉ thấy chế độ Phát sinh, người cố định là mình)
**When** S63 mở
**Then** `SegmentedControl` **Phát sinh hôm nay · Lên thực đơn**: Phát sinh → người (mặc định người đang xem; Cả nhà thì chọn), bữa (mặc định theo giờ), Thực phẩm, lượng → "Thêm" ghi `unplanned: true, status: eaten`; Lên thực đơn → ngày, bữa, nhiều người (chip), nhiều dòng Thực phẩm + lượng (mặc định khẩu phần gợi ý quy về đơn vị) → "Thêm vào thực đơn" ghi một batch; bộ chọn Thực phẩm có tìm không dấu, ⭐ trước, nhóm, "Thực phẩm mới" mở form của Story 21.5 (FR-75, UX-DR516)
**And** "Chép từ ngày khác": chọn ngày nguồn, người (hoặc Cả nhà), bữa (hoặc cả ngày) → chép sang ngày đang xem với trạng thái Chưa đánh dấu, bỏ món phát sinh và món đã xoá; một batch [ASSUMPTION]

**Given** hai máy sửa cùng một món khi offline
**When** cả hai có mạng
**Then** bản `edited_at` muộn hơn thắng, máy kia thấy bản thắng trong ≤ 5 giây (AD-12, NFR-2); xoá thắng sửa

**Given** test
**When** chạy
**Then** unit test use case (đánh dấu, đổi lượng, phát sinh, chép ngày) trên `memory/`; widget test S62, S63 (cả Người xem trên món của mình: chỉ trạng thái, lượng, phát sinh; trên món người khác: icon tắt); golden Windows `meals_item_sheet_compact` (+ `_200`), `meals_add_sheet_compact`, `meals_add_dialog_expanded`
**And** `integration_test` (Emulator, UJ-8 bước 1–3): bật Ăn uống → nhập file mẫu giả → Home thẻ → S61 đánh dấu một món Đã ăn, đổi lượng một món, thêm một món phát sinh → thẻ người đổi trạng thái → máy thứ hai (Người xem có hồ sơ gắn với mình) thấy thay đổi, đánh dấu Đã ăn và thêm món phát sinh cho mình được, món của người khác thì icon tắt; `takeScreenshot` ("meals_mark_eaten", "meals_item_sheet", "meals_unplanned")

## Epic 22: Ăn uống — đi chợ và theo dõi cân nặng

Từ thực đơn, cả nhà có danh sách đi chợ cho một khoảng bữa, gộp theo Thực phẩm và nhóm, đánh dấu "Đã mua" dùng chung thấy ngay trên máy người khác, gửi qua Zalo; mỗi người ghi cân nặng, so với đường cân kế hoạch, xem thâm hụt calo và bảng 7 tuần như file Excel. Chạy sau Epic 21.

**FRs:** FR-76, FR-77 · **UJ:** UJ-8 (bước 4–6) · **NFR:** NFR riêng của Ăn uống, NFR-2, NFR-11 · **Kiến trúc:** AD-7, AD-11, AD-12, AD-15, AD-21, AD-35 · **UX-DR:** UX-DR520–UX-DR523, UX-DR527, UX-DR528; component `shopping-row`, `weight-chart`, `nutrition-week-table`, `chart-frame`, `filter-chip`, `checkbox`, `segmented-control`

**Quy tắc chung của epic:** như Epic 21. Không Command mới, không collection mới ngoài AD-35.

### Story 22.1: Danh sách đi chợ theo khoảng bữa

As a Thành viên,
I want chọn "Tối nay + Sáng·Trưa·Phụ mai" (hay khoảng khác) và thấy mọi thứ cần mua của cả nhà đã gộp sẵn,
So that đi chợ một lần đủ đồ mà không phải cộng tay từ từng thực đơn.

**Acceptance Criteria:**

**Given** hàm thuần `mealRange(preset, baseDate)` trong `domain/nutrition/` với mã bữa `YYYYMMDD` + số bữa (1 sáng, 2 trưa, 3 phụ, 4 tối)
**When** tính
**Then** đúng như file Excel: "Tối nay + Sáng·Trưa·Phụ mai" = tối ngày gốc → phụ ngày gốc + 1; "Tối nay + Sáng mai" = tối ngày gốc → sáng ngày gốc + 1; "Cả ngày hôm nay" = sáng → tối ngày gốc; "Cả ngày mai" = sáng → tối ngày gốc + 1; "Cuối tuần (T7 + CN)" = sáng thứ Bảy kế tiếp (chính ngày gốc nếu là thứ Bảy; nếu ngày gốc là Chủ nhật thì thứ Bảy của tuần sau — như công thức `base + 7 − WEEKDAY`) → tối Chủ nhật sau đó; "Tuỳ chọn" = (ngày, bữa) → (ngày, bữa); `range_key` = "<mã đầu>-<mã cuối>"; khoảng ngược trả lỗi (FR-76)
**And** unit test mỗi ngày trong tuần cho preset Cuối tuần và mọi preset

**Given** hàm thuần `shoppingList(range, items, foods, profiles)`
**When** tính
**Then** lấy mọi món còn sống trong khoảng (theo mã bữa) của mọi hồ sơ còn sống, trừ món Không ăn; gộp theo Thực phẩm; cộng số lượng theo đơn vị của Thực phẩm và gram (số lượng × gram mỗi đơn vị); phần từng hồ sơ; nhóm theo nhóm Thực phẩm (thứ tự nhóm cố định như file Excel, nhóm tự thêm theo tên), trong nhóm theo `sort_order` rồi tên; Thực phẩm `ready_made` vào mục riêng **Mua sẵn / ăn ngoài** [ASSUMPTION — Q-NUT-3]; cách xem **Theo bữa**: mỗi bữa trong khoảng, món, lượng cho cả nhà và phần từng người (FR-76)
**And** unit test: món phát sinh có tính, món Không ăn không tính, Thực phẩm đã xoá vẫn có, hồ sơ đã xoá không có, đơn vị g không ghi quy đổi lại

**Given** tab Đi chợ (S67)
**When** mở
**Then** đầu tab: `filter-chip` sáu khoảng (mặc định "Tối nay + Sáng·Trưa·Phụ mai"), dòng khoảng cụ thể "Tối T7 13/12 → Phụ CN 14/12" (chạm đổi ngày gốc), "Tuỳ chọn…" mở sheet Từ (ngày + bữa) → Đến (ngày + bữa) có lỗi tại chỗ khi ngược; `SegmentedControl` **Theo nhóm · Theo bữa**; mỗi dòng `shopping-row` (tên, "3 phần · 450 g", "Minh 2 · Lan 1"; ô Đã mua ở Story 22.2); trống → `empty-state` "Không có món nào cần mua trong khoảng này" (UX-DR522)
**And** expanded hai cột (Theo nhóm | Theo bữa); compact và medium một cột; 320 px chữ 200% không tràn

**Given** test
**When** chạy
**Then** unit test provider dẫn xuất; widget test sheet Tuỳ chọn; golden Windows `meals_shopping_group_compact` (+ `_dark`, `_200`), `meals_shopping_meal_compact`, `meals_shopping_expanded`; bước `integration_test` mở Đi chợ với dữ liệu file mẫu giả, đổi khoảng, `takeScreenshot` ("meals_shopping")

### Story 22.2: Dấu đã mua dùng chung và gửi qua Zalo

As a người đi chợ,
I want đánh dấu món đã mua và người ở nhà thấy ngay, rồi gửi danh sách qua Zalo,
So that hai người không mua trùng hay quên món.

**Acceptance Criteria:**

**Given** S67, Chủ hộ hoặc Người ghi
**When** chạm ô Đã mua của một dòng
**Then** ghi `nutrition_shopping_ticks` ID UUID v5 `(hid, "nutrition:tick:" + range_key + ":" + food_id)` với `bought` đảo, qua `NutritionWriter`, offline được (`pending-pill`); dòng mờ gạch và xuống cuối nhóm [ASSUMPTION]; đầu danh sách "Đã mua n/m"; máy khác đang mở cùng khoảng thấy dấu trong ≤ 5 giây khi có mạng (FR-76, AD-7, AD-35, NFR-2)
**And** hai máy cùng đánh dấu một dòng khi offline → cùng một document, bản `edited_at` muộn hơn thắng; đổi lượng trong thực đơn không mất dấu; khoảng khác có dấu riêng; mục Mua sẵn / ăn ngoài không có ô

**Given** ⋮ › "Bỏ hết dấu đã mua" (hộp xác nhận)
**When** xác nhận
**Then** mọi dấu của khoảng đang xem chuyển `bought: false` trong một batch (không xoá document)
**And** Người xem, Người ghi tạm khoá: ô tắt kèm "Chỉ xem", không có mục bỏ dấu (UX-DR527) [ASSUMPTION: Q-NUT-2 không mở dấu Đã mua cho Người xem]

**Given** "Gửi danh sách"
**When** chạm
**Then** hàm thuần `shoppingShareText` dựng chữ thuần theo Ngôn ngữ giao diện: dòng tiêu đề "🛒 Đi chợ: <khoảng>", từng nhóm, từng dòng "☐/☑ <tên>: <lượng>", mục "Mua sẵn / ăn ngoài" với "•", dòng cuối "— Gửi từ OurMoney" [ASSUMPTION: định dạng]; Android mở bảng chia sẻ hệ thống (`share_plus`); web dùng Web Share API khi có, không có thì chép vào bộ nhớ tạm và snackbar "Đã chép danh sách — dán vào Zalo"; chạy offline; không SDK Zalo, không gửi qua máy chủ (FR-76, UX-DR523, AD-35)
**And** unit test chữ (vi, en, nhóm trống bị bỏ, dòng đã mua ☑); Analytics chỉ ghi sự kiện "chia sẻ danh sách" với số dòng, không tên món

**Given** test
**When** chạy
**Then** test Rules sẵn có của Story 21.2 phủ `nutrition_shopping_ticks` (thêm ca ID khác dạng vẫn nhận — Rules không kiểm dạng ID); widget test ô tắt với Người xem; golden Windows `meals_shopping_ticked_compact`
**And** `integration_test` (Emulator, UJ-8 bước 4–5): máy A đánh dấu hai dòng → máy B (cùng Hộ) thấy dấu → bỏ hết dấu → Gửi danh sách (web: kiểm chữ trong bộ nhớ tạm); `takeScreenshot` ("meals_shopping_ticked")

### Story 22.3: Nhật ký cân nặng và biểu đồ

As a người đang giảm cân,
I want ghi cân nặng và thấy điểm cân của mình so với đường kế hoạch,
So that biết mình đang đúng, nhanh hay chậm hơn kế hoạch.

**Acceptance Criteria:**

**Given** tab Cá nhân (S65), một hồ sơ
**When** Chủ hộ hoặc Người ghi (mọi hồ sơ), hoặc Người xem / Người ghi tạm khoá (chỉ hồ sơ gắn với mình; Vuong chốt 13/12/2026, Q-NUT-2), chạm "Ghi cân nặng"
**Then** sheet: ngày (mặc định hôm nay), cân nặng (kg, một số lẻ, 20–300), ghi chú (≤ 200) → lưu qua `NutritionWriter`, offline được; danh sách lần cân mới nhất trước: ngày, kg, "KH x kg · đúng hoặc đi trước kế hoạch" khi chênh (thực tế − kế hoạch) ≤ 0,2 kg, ngược lại "chậm hơn kế hoạch y kg" [ASSUMPTION]; chạm để sửa, xoá (Hoàn tác) (FR-77, UX-DR520)
**And** Người xem, Người ghi tạm khoá xem lần cân của người khác nhưng không có "Ghi cân nặng", sửa hay xoá ở hồ sơ không phải của mình; "Bắt đầu chặng mới từ lần cân gần nhất" của Story 21.4 nay dùng được

**Given** `weight-chart`
**When** hồ sơ có lần cân
**Then** `CustomPainter` trong `RepaintBoundary`, trong `chart-frame`: điểm cân thực tế (`primary`), đường cân kế hoạch liền (`planWeightOn` theo ngày), đường cân mục tiêu đứt, cùng `chart-line` (phân biệt bằng nét), trục ngày từ ngày bắt đầu tới ngày dự kiến đạt (hoặc lần cân mới nhất nếu muộn hơn); chú giải đủ chữ; "Xem dạng bảng" hiện ngày, cân thực tế, cân kế hoạch, chênh; dữ liệu vẽ tính trong provider, không trong `paint` (UX-DR520, docs/riverpod-guide.md)
**And** hồ sơ không giảm cân: không có đường kế hoạch; chưa có lần cân: `empty-state` "Chưa có lần cân nào" kèm "Ghi cân nặng"

**Given** test
**When** chạy
**Then** unit test chênh và nhãn; widget test sheet; golden Windows `meals_weight_compact` (+ `_dark`, `_200`), `meals_weight_expanded`; bước `integration_test` ghi một lần cân và `takeScreenshot` ("meals_weight_chart")

### Story 22.4: Thâm hụt calo và bảng 7 tuần

As a người đang giảm cân,
I want xem thâm hụt calo theo ngày, tuần và luỹ kế, cùng bảng 7 tuần như file Excel,
So that biết tuần này còn được ăn bao nhiêu và cả kế hoạch có đủ thâm hụt không.

**Acceptance Criteria:**

**Given** hàm thuần `weekTable(profile, items, foods, weights, fromWeek, count = 7)`
**When** tính
**Then** mỗi tuần kế hoạch (tuần 1 bắt đầu ngày bắt đầu kế hoạch): khoảng ngày; kcal kế hoạch (tổng kế hoạch) và thực tế (tổng thực tế, FR-75); mục tiêu tuần = ★ × 7 [ASSUMPTION — Q-NUT-1]; còn dư = mục tiêu tuần − thực tế ("Còn dư X kcal") hoặc vượt ("Vượt X kcal – cần bù"); số ngày vượt mục tiêu (`dayStatus` Vượt mục tiêu hoặc Vượt TDEE); thâm hụt đạt = Σ ngày có dữ liệu (TDEE − thực tế); thâm hụt cần = thâm hụt áp dụng × 7; ước giảm = đạt / 7700; luỹ kế đạt và cần; cân kế hoạch cuối tuần = cân bắt đầu − min(luỹ kế cần, tổng) / 7700; cân trung bình thực tế các lần cân trong tuần (trống nếu không có); protein trung bình/ngày = tổng / 7; hàng **Cả kế hoạch** "Đủ thâm hụt" hoặc "Thiếu N kcal thâm hụt" (FR-77)
**And** unit test với vector bịa: tuần chưa có dữ liệu, tuần có ngày Không ăn, tuần có món phát sinh, tuần sau ngày dự kiến, hồ sơ không giảm cân (thâm hụt cần 0)

**Given** S65 của một hồ sơ
**When** cuộn xuống dưới thẻ Cân nặng
**Then** thẻ **Thâm hụt**: luỹ kế đạt / cần tới hôm nay, ước đã giảm (kg); cột thâm hụt đạt so với cần theo tuần trong `chart-frame` có "Xem dạng bảng"; thẻ **Bảng 7 tuần** `nutrition-week-table`: compact là thẻ tuần gập được, medium+ là bảng cột đầu ghim cuộn ngang, hàng cuối "Cả kế hoạch", nút ‹ › xem 7 tuần trước / sau; "Vượt …" chữ `expense-text`, không tô nền (UX-DR521)
**And** tab Hôm nay: dòng tuần của `intake-card` dùng cùng `weekTable`

**Given** test
**When** chạy
**Then** unit test provider; golden Windows `meals_week_table_compact` (+ `_dark`, `_200`), `meals_week_table_medium`, `meals_personal_expanded`
**And** `integration_test` (Emulator, UJ-8 bước 6): file mẫu giả → Người B ghi cân → điểm mới trên biểu đồ → bảng 7 tuần có tuần hiện tại và hàng Cả kế hoạch; `takeScreenshot` ("meals_deficit", "meals_week_table")

## Epic 23: Ăn uống — thực đơn AI qua MCP và quyền dữ liệu

Thành viên nhờ AI của mình (Claude trên claude.ai, qua kết nối MCP của Epic 14) lên thực đơn 1–7 ngày cho một người theo mục tiêu; đề xuất chờ trong app, xem trước kcal và protein từng ngày, rồi Áp dụng hoặc Bỏ. App không gọi mô hình AI, không API key (Vuong 13/12/2026). Epic cũng hoàn thiện quyền với dữ liệu sức khoẻ (xoá hẳn, rời Hộ, xuất, chính sách bảo mật) và rà responsive, hiệu năng, automation cả module. Chạy sau Epic 22.

**FRs:** FR-79, FR-72 (xoá hẳn, rời Hộ), FR-31 (phần Ăn uống của file JSON) · **UJ:** UJ-8 (bước 7, và cả luồng) · **CR:** CR-12 · **NFR:** NFR riêng của Ăn uống, NFR-8, NFR-11 · **Kiến trúc:** AD-5, AD-6, AD-15, AD-24, AD-26, AD-35, AD-36 · **UX-DR:** UX-DR525, UX-DR526, UX-DR528, UX-DR529; component `meal-plan-preview`, `proposal-card`, `proposal-banner`, `danger-zone`

**Quy tắc chung của epic:** như Epic 21. Máy chủ MCP, token, OAuth, giới hạn tần suất, log và `expireProposals` là của Epic 14, chỉ thêm công cụ; không Function HTTP mới, không secret mới. Test Functions chỉ trên Firestore Emulator qua client của SDK như Story 14.2; không test nào gọi claude.ai hay mô hình AI.

### Story 23.1: Công cụ MCP đọc dữ liệu Ăn uống

As a Thành viên dùng Claude,
I want AI đọc được danh sách Thực phẩm, hồ sơ với mục tiêu đã tính và thực đơn của nhà mình,
So that AI gợi ý thực đơn đúng thứ nhà có và đúng mục tiêu từng người.

**Acceptance Criteria:**

**Given** `functions/src/nutrition/energy_plan.ts`
**When** chạy `node --test` với `test/fixtures/nutrition/energy_plan_vectors.json` của Story 21.1
**Then** bản TypeScript của `energyPlan` (và `itemNutrients`, `dayTotals`) cho cùng kết quả với Dart trên mọi vector (sai số 1e-6) (AD-35, AD-36)

**Given** S70 của Chủ hộ
**When** bật "Cho AI đọc và đề xuất thực đơn"
**Then** ghi `settings/nutrition.ai_enabled: true` (Rules của Story 21.2: chỉ Chủ hộ); công tắc tắt và có lối sang S41 khi "Cho phép kết nối AI trong Hộ" (FR-58) đang tắt; người khác thấy chỉ đọc (FR-79, UX-DR525) [ASSUMPTION — Q-NUT-5]

**Given** máy chủ `mcp` (Story 14.2, 14.5) và một request đã qua mọi kiểm tra của AD-26
**When** `settings/nutrition.enabled` và `ai_enabled` đều bật
**Then** request có thêm `list_foods` (Thực phẩm còn sống: id, tên, tên ngắn, đơn vị, gram mỗi đơn vị, dinh dưỡng /100 g, nhóm, ⭐, cách mua), `list_meal_profiles` (hồ sơ còn sống: id, tên hiển thị, các trường nhập và mục tiêu tính bằng `energy_plan.ts`: mức tối thiểu, TDEE, ★ ngày, mục tiêu tuần, protein, chất béo, carb, ngày dự kiến, đánh giá) và `list_meal_plan(profile_id?, from, to)` (≤ 31 ngày, ≤ 2.000 món, món còn sống kèm trạng thái, phát sinh, kcal tính sẵn) cho mọi Vai trò; một trong hai cờ tắt → các công cụ này không được đăng ký và gọi thẳng trả lỗi "Ăn uống chưa bật cho AI"; phạm vi OAuth `ledger:read` [ASSUMPTION] (FR-79, AD-36)
**And** mỗi lần gọi theo log và giới hạn tần suất của AD-26; log chỉ có công cụ, số dòng, kết quả, không tên món hay số liệu (AD-15); chỉ mục Firestore cho `list_meal_plan` thêm vào `firestore.indexes.json`

**Given** test Functions trên Emulator
**When** chạy `npm --prefix functions test`
**Then** có ca: hai cờ bật → ba công cụ trả đúng dữ liệu bịa; `enabled` tắt; `ai_enabled` tắt; khoảng > 31 ngày; Thành viên đã rời; Người xem đọc được; dữ liệu Hộ khác không lộ

### Story 23.2: Đề xuất thực đơn từ AI qua MCP

As a Thành viên dùng Claude,
I want nhờ AI lên thực đơn vài ngày cho một người và gửi về app thành một đề xuất,
So that thực đơn đúng mục tiêu được lên nhanh mà không tự ghi từng món.

**Acceptance Criteria:**

**Given** công cụ `propose_meal_plan(profile_id, mode: add | replace, items[{occurred_on, meal, food_id, quantity, cooking?, note?}], note?)` cho Chủ hộ và Người ghi không tạm khoá (phạm vi `ledger:propose`)
**When** AI gọi với dữ liệu hợp lệ
**Then** máy chủ kiểm: 1–7 ngày khác nhau, mỗi ngày từ hôm nay (giờ Việt Nam) tới hôm nay + 30, tối đa 60 món [ASSUMPTION], `profile_id` và mọi `food_id` là document còn sống của Hộ, `quantity` > 0 và ≤ 10000, `meal` hợp lệ, chuỗi trong giới hạn của AD-35; rồi tạo đúng một document `households/{hid}/private/{membership_id}/proposals/{id}` (UUID v7) với `action: meal_plan`, `target_id = profile_id`, `payload = {mode, items, note}`, `status: pending`, `expires_at` + 7 ngày; trả id đề xuất và tóm tắt (số ngày, số món, tổng kcal mỗi ngày so với ★ tính bằng `energy_plan.ts`) (FR-79, AD-36)
**And** tính vào giới hạn 100 đề xuất chờ và tần suất của AD-26; `audit_log` một dòng (công cụ, số ngày, số món, kết quả) không tên món, lượng, kcal hay cân nặng; `expireProposals` của Epic 14 dọn đề xuất `meal_plan` hết hạn như loại khác (thêm assert)

**Given** dữ liệu sai
**When** AI gọi
**Then** trả lỗi MCP rõ ràng, không tạo gì: Người xem / Người ghi tạm khoá ("Không có quyền đề xuất"), cờ Ăn uống tắt, ngày ngoài khoảng, quá 7 ngày hoặc 60 món, Thực phẩm hay hồ sơ không có hoặc đã xoá, đủ 100 đề xuất chờ

**Given** `docs/mcp.md`
**When** cập nhật
**Then** mục "What the AI can see / propose" thêm bốn công cụ Ăn uống và hai cờ cần bật; thêm mục ngắn "Ví dụ: lên thực đơn trên claude.ai" với một câu nhắc mẫu (ví dụ "Lên thực đơn 3 ngày tới cho <tên hồ sơ>, đúng mục tiêu kcal và protein, chỉ dùng thực phẩm nhà có, bữa phụ nhẹ") và các bước Claude sẽ gọi (`list_meal_profiles` → `list_foods` → `list_meal_plan` → `propose_meal_plan`) rồi xác nhận trong app; không có dữ liệu thật trong ví dụ

**Given** test Functions trên Emulator
**When** chạy
**Then** có ca cho mọi điều kiện trên, cả `mode: replace` lẫn `add`, và test Rules sẵn có của `proposals` nhận `action: meal_plan` (chủ vùng chỉ đổi `status`, `resolved_at`)

### Story 23.3: Xem trước và áp dụng thực đơn AI

As a Chủ hộ hoặc Người ghi đã nhờ AI,
I want xem từng ngày của thực đơn AI so với mục tiêu rồi mới áp dụng,
So that không có món nào vào thực đơn khi mình chưa đồng ý.

**Acceptance Criteria:**

**Given** một đề xuất `meal_plan` đang chờ trong vùng riêng của tôi
**When** mở app
**Then** S42 có `proposal-card` "Thực đơn N ngày cho <tên> · M món" (chạm mở S68; "Xác nhận tất cả" bỏ qua thẻ này); S61 có dải `proposal-banner` "1 thực đơn đề xuất từ AI" mở S68; bản app trước đó bỏ qua `action` lạ không lỗi (UX-DR526, AD-36)

**Given** S68 (route `/household/meals/proposal/:id`; màn toàn phần, expanded hộp thoại 720)
**When** mở
**Then** đầu: người, khoảng ngày, ứng dụng AI, giờ, chế độ ("Thêm vào thực đơn" / "Thay các món chưa đánh dấu"); mỗi ngày một `meal-plan-preview`: tổng kcal / ★ và protein / mục tiêu của thực đơn **sau khi áp dụng** (hàm thuần trên món hiện có + món đề xuất − món sẽ thay), `intake-status-tag`, các bữa và món, món sẽ thay gạch với `row-tag` "Sẽ thay"; ghi chú AI trong khung; "Áp dụng" · "Bỏ" (FR-79, UX-DR526)
**And** Thực phẩm hay hồ sơ đã xoá sau khi đề xuất → dòng cảnh báo, chỉ có Bỏ; Người xem, Người ghi tạm khoá không có Áp dụng, kể cả cho hồ sơ gắn với chính mình (Q-NUT-2)

**Given** chạm "Áp dụng"
**When** use case chạy (offline được)
**Then** một batch qua `NutritionWriter`: tạo món mới ID UUID v5 `(proposal_id, chỉ số món)`, `origin: ai`, `proposal_id`, `status: open`; `replace` xoá mềm các món `open`, không phát sinh, của hồ sơ trong đúng các cặp (ngày, bữa) có trong đề xuất; rồi đổi `status` đề xuất sang `confirmed`; áp dụng lại (hai máy, gửi lại) không tạo trùng; snackbar "Đã thêm M món" + "Xem" mở S61 ngày đầu (AD-36, AD-7)
**And** "Bỏ" đổi `status` sang `dismissed` (Hoàn tác 5 giây)

**Given** test
**When** chạy
**Then** unit test use case (add, replace, gửi lại không trùng, món đã đánh dấu không bị thay); widget test S68 (cảnh báo, Người xem); golden Windows `meals_ai_preview_compact` (+ `_200`), `meals_ai_preview_expanded`, `proposals_meal_plan_card_compact`
**And** `integration_test` (Emulator): tạo đề xuất `meal_plan` bằng handler MCP (như test của Epic 14) → S61 dải → S68 → Áp dụng → món hiện ở S61; `takeScreenshot` ("meals_ai_preview", "meals_ai_applied")

### Story 23.4: Quyền với dữ liệu sức khoẻ Ăn uống

As a người có hồ sơ ăn uống,
I want xoá hẳn hồ sơ và dữ liệu của mình, dữ liệu đi theo khi tôi rời Hộ hay xoá tài khoản, và có trong file xuất,
So that dữ liệu sức khoẻ của tôi nằm trong tay tôi.

**Acceptance Criteria:**

**Given** Command mới `purgeNutritionProfile(hid, profile_id)` (dùng `defineCommand`, cần mạng)
**When** Chủ hộ, hoặc Thành viên có `membership_id` của hồ sơ, gọi
**Then** ghi xác ghi (`deleted_at` + `server_updated_at`) rồi xoá cứng hồ sơ, mọi `nutrition_plan_items` và `nutrition_weights` có `profile_id` đó, theo job tiếp tục được; người khác bị từ chối; `audit_log` không có tên hay số liệu (FR-72, AD-5, AD-35, CR-12)
**And** S66 `DangerZone` "Xoá hẳn hồ sơ và dữ liệu" (gõ tên để xác nhận) gọi Command; máy khác thấy hồ sơ biến mất

**Given** `removeMember`, `leaveHousehold`, `deleteAccount`
**When** chạy cho một người có hồ sơ gắn `membership_id`
**Then** cùng job xoá hẳn hồ sơ đó và dữ liệu của nó bằng phần lõi của `purgeNutritionProfile`; hồ sơ không gắn ai và hồ sơ của người khác giữ nguyên (Vuong chốt 13/12/2026, Q-NUT-6)
**And** test Functions trên Emulator cho ba Command và cho `purgeNutritionProfile` (quyền, job chạy tiếp, xác ghi)

**Given** xuất JSON đầy đủ (Story 5.2)
**When** Hộ có dữ liệu Ăn uống
**Then** file có năm collection Ăn uống và `settings/nutrition` theo tên trường kỹ thuật, nâng `schema_version` của file theo quy tắc của `ledger_json.dart`; nhập lại file JSON (Story 9.5 khi có) không thuộc story này (FR-31, CR-3)

**Given** `web/privacy/index.html`
**When** cập nhật
**Then** thêm đoạn "Dữ liệu sức khoẻ (module Ăn uống)" bản `vi` và `en`: loại dữ liệu, mục đích, cả Hộ thấy, đồng ý khi bật và khi lập hồ sơ, không gửi tới quảng cáo hay Analytics, chỉ tới AI khi Chủ hộ bật và Thành viên tự kết nối, xoá hẳn được; ghi chú trong mã nguồn rằng câu chữ chờ xác nhận pháp lý [ASSUMPTION — Q-NUT-7] (CR-12)

**Given** test
**When** chạy
**Then** test quét sự kiện Analytics và log của module (bằng `services/analytics` giả) không chứa chuỗi tên món, tên hồ sơ, số kcal hay cân nặng từ dữ liệu test; golden Windows `nutrition_profile_purge_compact`; bước `integration_test` xoá hẳn một hồ sơ và `takeScreenshot` ("meals_purge")

### Story 23.5: Responsive, hiệu năng và automation cả module

As a gia đình dùng điện thoại, Galaxy Fold, iPad và máy tính,
I want module Ăn uống dùng tốt ở mọi cỡ màn, nhanh với dữ liệu nhiều năm,
So that ai trong nhà cũng dùng được trên thiết bị của mình.

**Acceptance Criteria:**

**Given** S61–S70 và thẻ Home
**When** chạy `layout_stress_test` ở 320 px chữ 200%, 280 dp (Fold gập), 673 dp (Fold mở), 768 × 1024 (iPad dọc), 1024 × 768 (iPad ngang), 1280 × 800, xoay dọc/ngang
**Then** không tràn, không cắt số kcal; lớp cửa sổ đổi theo bề rộng (compact < 600, medium 600–839, expanded ≥ 840) và giữ ngày, người, khoảng đi chợ, tab khi đổi cỡ hay xoay (EXPERIENCE §Ăn uống › Cỡ màn, UX-DR528)
**And** golden Windows bổ sung cho mọi màn còn thiếu ở medium và expanded

**Given** dữ liệu sinh trong test: 4 hồ sơ, 2 năm thực đơn (≈ 35.000 món), 500 Thực phẩm, 400 lần cân
**When** mở Hôm nay, đổi ngày, mở Cá nhân, mở Đi chợ khoảng Cuối tuần
**Then** mỗi thao tác dựng xong ≤ 1 giây trong test hiệu năng (profile mode khi chạy được, nếu không thì đếm thời gian provider) [ASSUMPTION]; widget test đếm lần dựng cho thấy đổi trạng thái một món chỉ dựng lại dòng đó và thẻ người của nó (docs/riverpod-guide.md)

**Given** semantics
**When** dùng TalkBack / trình đọc màn hình web
**Then** icon trạng thái món, ô Đã mua, biểu đồ cân (qua "Xem dạng bảng"), bảng 7 tuần đọc được đủ chữ; thứ tự tiêu điểm theo thứ tự nhìn; vùng chạm ≥ 48

**Given** `integration_test/app_test.dart` (Emulator; web headless như CI; Android ở `--android-qa`)
**When** chạy luồng UJ-8 đầy đủ với file mẫu giả
**Then** bật Ăn uống → nhập file → Hôm nay đánh dấu, đổi lượng, phát sinh → Đi chợ, Đã mua, Gửi danh sách → ghi cân, bảng 7 tuần → đề xuất AI (tạo qua handler) → Áp dụng; `takeScreenshot` ở mỗi bước chính và ở bản web 1280 × 800, để GIF của CI cho thấy cả luồng

## Epic 24: Dùng thật trên web — sửa theo phản hồi của gia đình

Các việc Vuong yêu cầu khi bắt đầu dùng thật bản web (29–31/12/2026). Làm trực tiếp theo phản hồi, không qua `run_epic.sh`; story 24.1–24.7 được ghi lại sau khi đã phát hành, theo nội dung các PR. Quảng cáo web là Story 17.6.

**Quyết định của Vuong:** (1) bản web trước, chưa phát hành Android; (2) bỏ chạy automation trên máy ảo Android cho các PR này, dùng bản chạy web của CI; (3) dùng PNJ và Vietcombank trên `prod`; (4) "Quỹ riêng" gọi là "Tài khoản riêng", có đủ loại và nhóm.

### Story 24.1: Phát hành bản web `prod` và tên miền riêng

As a Chủ hộ,
I want mở OurMoney trên tên miền riêng, đăng nhập được ở mọi mạng,
So that cả nhà dùng thật bản web.

*Nguồn: PR #102, #103, #106 (29–30/12/2026).*

**Acceptance Criteria:**

**Given** bản `prod` web
**When** Vuong chạy `tool/release/prod_web.sh` với `--confirm-prod` từ `origin/main` sạch
**Then** Rules, index, Functions và bản web lên `ourmoney-prod`, phục vụ ở `ourmoney.wmv.io.vn`; `dev` ở `ourmoney-dev.wmv.io.vn`; CI không bao giờ deploy `prod`

**Given** mạng chặn `firebaseapp.com`
**When** người dùng đăng nhập Google
**Then** trang đăng nhập đi qua chính tên miền của app (`worker/firebase_auth_proxy.js`), không chuyển cookie

### Story 24.2: Nhập file lớn nhanh, tài khoản nhập vào đúng nhóm

As a Chủ hộ chuyển từ Money Manager,
I want nhập file hàng nghìn dòng trong khoảng một phút và thấy tài khoản nằm đúng nhóm,
So that không phải chờ hay xếp lại bằng tay.

*Nguồn: PR #108 (30/12/2026).*

**Acceptance Criteria:**

**Given** file 6.600 dòng
**When** nhập
**Then** xong trong khoảng một phút trên bản web (đo với Emulator), rời màn nhập không mất tiến độ

**Given** Hộ chưa có nhóm của một loại tài khoản
**When** nhập có tài khoản loại đó
**Then** nhóm mặc định được tạo và tài khoản nằm trong nhóm; tài khoản cũ chưa xếp nhóm được gom bằng một nút ở S24

### Story 24.3: Đổi loại tài khoản, xoá vĩnh viễn, ô nhập rõ và logo mới

As a Chủ hộ,
I want đổi loại tài khoản đã nhập, xoá hẳn tài khoản đã xoá, và nhận ra ngay ô nào nhập được,
So that sổ gọn và dễ dùng.

*Nguồn: PR #108 (30/12/2026).*

**Acceptance Criteria:**

**Given** một tài khoản chung không phải thẻ hay vàng
**When** Chủ hộ đổi loại
**Then** Số dư và Giao dịch giữ nguyên; ngân hàng có thẻ ghi nợ liên kết giữ loại

**Given** một tài khoản đã xoá
**When** Chủ hộ chọn "Xoá vĩnh viễn" và xác nhận
**Then** Command `purgeAccount` xoá Thu, Chi, Ảnh, lịch sử sửa của nó; Chuyển khoản còn lại nên số dư tài khoản khác không đổi

**Given** mọi form
**When** mở
**Then** ô nhập nền trắng có viền thấy rõ, giá trị chỉ đọc nền xám; logo mới ở Android, web và favicon

### Story 24.4: Chuyển tài khoản chung thành tài khoản riêng

As a Chủ hộ,
I want chuyển một tài khoản chung thành tài khoản riêng của mình,
So that tiền cá nhân lỡ để chung không còn ai khác thấy.

*Nguồn: PR #109 (30/12/2026).*

**Acceptance Criteria:**

**Given** một tài khoản chung không phải thẻ, vàng, không liên kết thẻ
**When** Chủ hộ xác nhận chuyển
**Then** Command `moveAccountToPrivate` đưa tài khoản, Thu, Chi, Ảnh, lịch sử, Mẫu, Định kỳ sang vùng riêng; Chuyển khoản với tài khoản chung ở lại sổ chung dưới bí danh `pf:`

**Given** tài khoản đã chuyển
**When** thành viên khác mở app
**Then** không thấy tên, số dư hay Thu, Chi của nó

### Story 24.5: Giá vàng PNJ và tỷ giá Vietcombank trên `prod`

As a Chủ hộ,
I want có giá vàng và tỷ giá mới mỗi giờ,
So that tài sản quy đổi sát giá thị trường.

*Nguồn: PR #110 (31/12/2026).*

**Acceptance Criteria:**

**Given** `prod`
**When** `refreshMarketPrices` chạy
**Then** đọc PNJ (vàng miếng SJC, nhẫn, nữ trang) và Vietcombank, dự phòng ExchangeRate-API; SJC và DOJI không bật (lý do ở `docs/market-prices.md`)

### Story 24.6: Tài khoản chung và Tài khoản riêng

As a Thành viên,
I want có tài khoản riêng đủ loại và theo nhóm, tách khỏi tài khoản chung,
So that tiền cá nhân chỉ mình tôi thấy.

*Nguồn: PR #111 (31/12/2026).*

**Acceptance Criteria:**

**Given** tab Tài khoản
**When** mở
**Then** có hai đoạn "Tài khoản chung" (gồm Quỹ chung) và "Tài khoản riêng"; tài khoản riêng chọn được mọi loại thường (không thẻ; vàng riêng dùng loại Quỹ)

**Given** tài khoản riêng không có nhóm
**When** hiện ở đoạn Tài khoản riêng
**Then** nằm dưới tên loại của nó; tạo tài khoản riêng không bao giờ tạo nhóm chung mới, vì nhóm ai cũng đọc được (từ Story 24.19 có nhóm riêng)

### Story 24.7: Bản web nhẹ trên điện thoại, cỡ chữ theo hệ thống

As a người dùng bản web cài trên điện thoại,
I want cuộn, chạm mượt và cỡ chữ vừa mắt,
So that dùng hằng ngày không khó chịu.

*Nguồn: PR #111 (31/12/2026).*

**Acceptance Criteria:**

**Given** trình duyệt điện thoại
**When** mở app
**Then** cây trợ năng không bật sẵn (trình đọc màn hình tự bật được); trình duyệt Chromium chạy bản WebAssembly, còn lại chạy JavaScript

**Given** Cài đặt › cỡ chữ
**When** chọn
**Then** mặc định theo cỡ chữ của máy, chỉnh được 50–200%

### Story 24.8: Loại vàng theo giá thị trường, tỷ giá điền sẵn

As a Chủ hộ của Hộ dùng VND,
I want chọn nguồn giá khi tạo Loại vàng và thấy sẵn tỷ giá USD,
So that không phải tự tra và gõ giá.

*Nguồn: 31/12/2026.*

**Acceptance Criteria:**

**Given** S54 và ảnh chụp giá có sản phẩm
**When** chọn một "Nguồn giá"
**Then** `price_key` được lưu, giá mua vào mới nhất đổi sang đơn vị đã chọn được điền sẵn (tên cũng vậy nếu còn trống); giá không sửa lưu `rate_source: market`; giá cũ hơn 72 giờ không điền

**Given** Loại vàng đã có
**When** sửa
**Then** đổi được nguồn giá hoặc về "Chỉ nhập tay"; giá mới đến qua "Cập nhật giá" hay Tự áp dụng như Story 16.4

**Given** "Thêm Tiền tệ phụ"
**When** mở và có tỷ giá thị trường
**Then** ô tỷ giá được điền sẵn, sửa được, chỉ lưu khi bấm Lưu

### Story 24.9: Xoá nhóm chỉ còn tài khoản riêng dùng

As a Chủ hộ,
I want xoá nhóm không còn Tài khoản chung nào,
So that danh sách không còn nhóm thừa.

*Nguồn: 31/12/2026.*

**Acceptance Criteria:**

**Given** nhóm trống hoặc chỉ có tài khoản riêng
**When** Chủ hộ mở menu ⋮ của nhóm ở S24
**Then** có "Xoá nhóm"; hộp thoại nói tài khoản riêng trong nhóm giữ Số dư và Giao dịch, chuyển sang xếp theo loại, và không cho biết nhóm có tài khoản riêng của ai hay không

**Given** nhóm còn Tài khoản chung, kể cả đang ẩn
**When** mở menu ⋮
**Then** không có "Xoá nhóm"

### Story 24.10: Báo có bản mới trên web

As a người dùng app web cài trên điện thoại,
I want được báo khi có bản mới và cập nhật bằng một nút,
So that không phải tắt hẳn rồi mở lại app hai lần.

*Nguồn: 31/12/2026. Bổ sung Story 1.9 và 1.10.*

**Acceptance Criteria:**

**Given** app web đang mở bản cũ và đã phát hành bản mới
**When** người dùng quay lại app (cách lần kiểm tra trước ít nhất 5 phút) hoặc app mở quá 30 phút
**Then** bản mới được tải ngầm, xong thì hiện "Đã có bản mới của OurMoney" và nút "Cập nhật" dưới thanh trên; app không tự tải lại nên không mất phần đang nhập

**Given** thông báo đang hiện
**When** chạm "Cập nhật"
**Then** trang tải lại vào bản mới; nếu trình duyệt chưa cho thay (còn tab khác đang mở app) thì bản cũ chạy tiếp và thông báo vẫn còn

**Given** máy đang offline
**When** app mở
**Then** chỉ hiện dải "Offline", không hiện thông báo bản mới

### Story 24.11: Thêm chủ đề màu, mở miễn phí tất cả; icon rõ ở chế độ tối

As a Người dùng,
I want chọn trong nhiều chủ đề màu mà không bị khoá, và thấy rõ mọi nút ở chế độ tối,
So that app hợp ý mình.

*Nguồn: Vuong, 31/12/2026. Bổ sung Story 1.11.*

**Acceptance Criteria:**

**Given** Cài đặt › Chủ đề màu
**When** mở
**Then** có 29 chủ đề, không chủ đề nào khoá; chạm là áp dụng và lưu cho Người dùng; mọi chủ đề đạt các cặp tương phản ở DESIGN, sáng lẫn tối

**Given** chế độ tối
**When** mở màn có nút icon không đặt màu riêng (như kỳ trước, kỳ sau ở chi tiết tài khoản)
**Then** icon hiện màu sáng, đọc được trên nền tối

### Story 24.12: Xoá được danh mục có nhiều danh mục con

As a Chủ hộ,
I want xoá danh mục có nhiều danh mục con và chuyển Giao dịch sang danh mục khác,
So that dọn được danh mục nhập từ Money Manager.

*Nguồn: lỗi Vuong báo 31/12/2026 (danh mục Food có 8 danh mục con). Bổ sung Story 3.18.*

**Acceptance Criteria:**

**Given** danh mục có từ 5 danh mục con trở lên
**When** chọn danh mục nhận rồi xoá
**Then** danh mục và mọi danh mục con được xoá, Giao dịch chuyển sang danh mục nhận; app tự chia thành nhiều lượt ghi vì Rules giới hạn số lần đọc mỗi lượt

**Given** vừa xoá xong
**When** chạm "Hoàn tác"
**Then** danh mục và đúng các danh mục con vừa xoá được khôi phục, Giao dịch về chỗ cũ

### Story 24.13: Biểu đồ tròn trong Báo cáo

As a Thành viên,
I want xem báo cáo dạng biểu đồ tròn,
So that thấy ngay tiền đi vào đâu, như ở Money Manager.

*Nguồn: Vuong, 31/12/2026. Thay thanh xếp chồng của Story 4.6.*

**Acceptance Criteria:**

**Given** Báo cáo theo Danh mục, Tài khoản tiền hoặc Người tạo có khoản lớn hơn 0
**When** mở
**Then** có biểu đồ vòng, mỗi khoản một lát cùng màu với danh sách, giữa vòng là tổng; từ hai khoản dưới 3% gộp thành "Các mục nhỏ (N)"; khoản âm không có lát nhưng vẫn ở danh sách

**Given** biểu đồ vòng
**When** chạm một lát
**Then** lát nhô ra, giữa vòng hiện tên, số tiền và %; chạm lại lát thì về tổng; chạm giữa vòng thì mở và cuộn tới hàng đó

**Given** trình đọc màn hình hoặc cỡ chữ 200%
**When** xem Báo cáo
**Then** "Xem dạng bảng" vẫn có đủ số liệu và chữ trong vòng không bị cắt

### Story 24.14: Sổ và chi tiết Tài khoản tiền dùng chung một giao diện

As a Thành viên,
I want Sổ và trang chi tiết Tài khoản tiền trông và dùng giống hệt nhau,
So that đọc được từng ngày, đổi tháng nhanh và không phải học hai cách.

*Nguồn: Vuong, 31/12/2026 ("Cái UI của sổ và của tài khoản phải làm giống hệt nhau. Tạo 1 component dùng chung"; duyệt mẫu "Màu kiểu A, số dư là tổng tài sản trừ nợ, cả điện thoại lẫn máy tính"). Đổi UX-DR187, UX-DR242, UX-DR430, UX-DR432 và tiêu đề ngày của Story 4.12.*

**Acceptance Criteria:**

**Given** Sổ › Ngày hoặc S26/S27 trên điện thoại
**When** cuộn danh sách
**Then** bộ chuyển cách xem cuộn đi, khoảng và ba tổng (Thu/Tiền vào, Chi/Tiền ra, Số dư cuối kỳ) vẫn ở trên; hàng chạy hết chiều ngang, không có thẻ

**Given** một ngày có Giao dịch
**When** xem danh sách hoặc bảng
**Then** ngày là một dải màu nhạt theo chủ đề với ô số ngày, thứ, số dư cuối ngày chỉ con số (≥ 0 màu Thu, âm màu Chi) và tổng của ngày; ở Sổ số dư là tài sản ròng cuối ngày, ở S26/S27 là Số dư của Tài khoản tiền; chữ trên dải đạt tương phản 4.5 ở mọi chủ đề, sáng và tối

**Given** Sổ hoặc S26/S27 trên điện thoại
**When** lướt sang trái hoặc sang phải
**Then** hiện khoảng sau hoặc khoảng trước; lướt bắt đầu sát mép màn, lướt ngắn, hoặc khi đang chọn nhiều thì không đổi

**Given** S26/S27
**When** tìm, lọc hoặc nhấn giữ một hàng
**Then** tìm, lọc và chọn nhiều như Sổ, với trạng thái riêng cho từng Tài khoản tiền; số dư ẩn khi đang tìm hoặc lọc

**Given** cửa sổ expanded
**When** xem Sổ hoặc S26/S27
**Then** cả hai là cùng một bảng (Danh mục · Tài khoản tiền · Ghi chú · Số tiền, dải ngày, ô chọn), khoảng và tổng ở đầu bảng và ghim khi cuộn

### Story 24.15: Bỏ Trang chủ, app mở ở Sổ

As a Thành viên,
I want mở app là thấy Sổ và có nút Cài đặt ở thanh dưới,
So that bớt một màn không cần và tới cài đặt nhanh hơn.

*Nguồn: Vuong, 31/12/2026 ("Bỏ Trang chủ luôn… Đưa màn hình mặc định là sổ, đưa thêm một button cài đặt xuống thanh dưới"). Thay S10 và các UX-DR của Home, đổi UX-DR182, UX-DR183, UX-DR195, UX-DR442, UX-DR443 và mục tiêu 3 thao tác của FR-16.*

**Acceptance Criteria:**

**Given** Thành viên đã vào Hộ
**When** mở app, đăng nhập xong hoặc mở địa chỉ cũ `/home`
**Then** hiện Sổ

**Given** điện thoại
**When** xem thanh dưới
**Then** có Sổ · Báo cáo · [+] · Tài khoản · Cài đặt (Người xem: không có [+]); "Cài đặt" mở hub "Hộ và Cài đặt"; thanh trên không còn nút ⚙; máy tính có cùng các mục ở thanh bên

**Given** có thay đổi chờ đồng bộ, thay đổi cần xem lại, đề xuất từ AI hoặc thông báo chung
**When** xem Sổ
**Then** chúng nằm ở đầu Sổ; không có gì thì không chiếm chỗ

**Given** Hộ có Mẫu và người dùng được ghi
**When** chạm [+]
**Then** đầu form có hàng Mẫu; chạm một Mẫu thì form được điền, Mẫu có số tiền thì Lưu được ngay; sửa hoặc chép Giao dịch thì không có hàng này

**Given** Hộ bật Ăn uống và có hồ sơ
**When** mở Cài đặt
**Then** thẻ "Hôm nay ăn gì" ở đầu hub

### Story 24.16: Bảng Sổ vừa bề ngang, không cuộn ngang

As a Thành viên dùng máy tính,
I want bảng Sổ luôn vừa cửa sổ,
So that thấy đủ danh mục, tài khoản, ghi chú và số tiền mà không phải cuộn ngang.

*Nguồn: Vuong, 01/01/2027 ("Chỉnh bảng Sổ để không phải cuộn ngang luôn đi"). Thay phần "cuộn ngang, cột số tiền dính phải" của UX-DR58 và UX-DR300, và phím ←/→ cuộn cột.*

**Acceptance Criteria:**

**Given** cửa sổ expanded từ 840 trở lên, cỡ chữ tới 200%
**When** xem Sổ hoặc S26/S27
**Then** các cột chia nhau vừa bề ngang của bảng, không có thanh cuộn ngang

**Given** chỗ cho các cột trước "Số tiền" dưới 640 (nhân theo cỡ chữ)
**When** xem bảng
**Then** không có cột Ghi chú, ghi chú nằm một dòng dưới Danh mục của hàng đó

### Story 24.17: Bộ màu "Đá quý" cho biểu đồ

As a Thành viên xem Báo cáo,
I want biểu đồ có màu trầm, sang, không chói và không có vân sọc,
So that nhìn biểu đồ dễ chịu và vẫn phân biệt được các danh mục.

*Nguồn: Vuong, 01/01/2027 ("Tôi cần 1 bộ màu nhìn sang trọng hơn"), chọn mẫu A. Thay bảng màu V1 của UX-DR19, vân chéo của UX-DR20 và giới hạn của UX-DR22.*

**Acceptance Criteria:**

**Given** biểu đồ vòng ở Báo cáo hoặc Đám tiệc, sáng hoặc tối
**When** xem
**Then** các lát dùng bảng màu V2 "Đá quý", góc bo 4, cách nhau 3; "Khác" màu xám

**Given** danh mục dùng lại một màu
**When** xem lát và dấu màu trong danh sách
**Then** màu là sắc nhạt của màu đó, không có vân chéo

**Given** Ghi chú theo ngày đã có màu
**When** xem Sổ
**Then** màu gờ giữ nguyên như trước

### Story 24.18: Trang quản trị trên app Android

As a người vận hành OurMoney,
I want mở trang quản trị ngay trong app Android,
So that không phải mở bản web trên điện thoại.

*Nguồn: Vuong, 02/01/2027 ("Làm thêm cho bản app mobile luôn"). Chốt UX-Q35.*

**Acceptance Criteria:**

**Given** app Android, tài khoản có claim `admin`
**When** mở Cài đặt
**Then** có hàng "Quản trị OurMoney", mở trang quản trị như bản web

**Given** tài khoản không có claim `admin`
**When** mở Cài đặt hoặc vào `/admin`
**Then** không có lối vào, `/admin` về Sổ; Command quản trị vẫn kiểm claim ở máy chủ

**Given** đang ở trang quản trị trên Android
**When** bấm nút Back của máy
**Then** lùi một cấp (chi tiết người dùng → danh sách → Tổng quan → app), không thoát app

### Story 24.19: Nhóm và sắp xếp cho Tài khoản riêng

As a Thành viên có Tài khoản riêng,
I want tạo nhóm và sắp xếp Tài khoản riêng y như Tài khoản chung,
So that danh sách của tôi gọn theo ý tôi mà không ai khác thấy.

*Nguồn: Vuong, 02/01/2027 ("Thêm tính năng sắp xếp và phân chia nhóm cho tài khoản riêng giống hệt behavior hiện tại của tài khoản dùng chung"). Mỗi người có bộ nhóm riêng trong vùng riêng (AD-3), vì nhóm chung ai trong Hộ cũng đọc được tên và chỉ Chủ hộ sửa được. Thay quy định của Story 24.7 là Tài khoản riêng dùng nhóm chung và không tạo nhóm.*

**Acceptance Criteria:**

**Given** Chủ hộ hoặc Người ghi ở Tài khoản riêng (S29)
**When** mở ⋮ trên thanh trên
**Then** có "Tạo nhóm" và "Sắp xếp"; chế độ Sắp xếp kéo thả, Lên / Xuống cho nhóm và Tài khoản, "Chuyển tới nhóm…", "Xong", như S24

**Given** một nhóm riêng
**When** mở ⋮ của nhóm
**Then** có "Đổi tên nhóm", và "Xoá nhóm" khi nhóm không còn Tài khoản nào (tính cả Tài khoản đã ẩn)

**Given** Tài khoản riêng chưa có nhóm
**When** xem S29
**Then** nằm dưới tên loại; nút "Xếp tài khoản chưa có nhóm theo loại" tạo nhóm riêng theo loại

**Given** tạo Tài khoản riêng
**When** chọn nhóm
**Then** chỉ có nhóm riêng của mình, mặc định nhóm của loại hoặc "Nhóm mới: …"; không nhóm chung nào được tạo

**Given** Tài khoản riêng còn nằm trong nhóm chung từ trước
**When** mở Sắp xếp hoặc đổi tên nhóm đó ở S29
**Then** app tạo nhóm riêng cùng tên (hoặc tên mới), chuyển các Tài khoản riêng vào đúng thứ tự cũ; nhóm chung và Tài khoản chung không đổi

**Given** Thành viên khác, kể cả Chủ hộ
**When** đọc hay ghi nhóm riêng của người khác
**Then** Rules từ chối; rời Hộ thì nhóm riêng bị xoá cùng vùng riêng; Người xem chỉ xem, không có menu
