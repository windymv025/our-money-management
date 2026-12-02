---
title: 'Story 3.13: Chi tiết Tài khoản tiền và điều chỉnh số dư'
type: 'feature'
created: '2026-12-01'
baseline_revision: '6de05663d829a6beed6b259fdf5a675a57535eb4'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-4-tai-khoan-tien-va-nhom.md'
  - '{project-root}/_bmad-output/implementation-artifacts/spec-3-10-so-theo-ngay-va-chi-tiet-giao-dich.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Nhãn đọc "Số dư thực tế" của AmountInput trên màn điều chỉnh số dư chưa có test semantics.
    evidence: |-
      AmountInput dùng `widget.label ?? l10n.amountInputLabel` cho cả chữ hiện và nhãn đọc; test chỉ kiểm chữ hiện (find.text), không có bySemanticsLabel, amount_input_test không có ca label tuỳ chỉnh. Đổi dòng semantics về amountInputLabel sẽ không làm test nào đỏ.
    location: >-
      lib/presentation/amount/amount_input.dart
    severity: low
---

<intent-contract>

## Intent

**Problem:** Chạm một Tài khoản tiền ở S24 chỉ mở S25 (sửa, riêng Chủ hộ), ở Home thì không làm gì: không ai xem được một tài khoản theo Ngày / Tháng / Năm (FR-7). Chủ hộ cũng không có cách đưa Số dư về khớp ngân hàng bằng một Giao dịch rõ ràng (FR-8): `TransactionOrigin.adjustment` và tag "Điều chỉnh" đã có nhưng không có gì tạo ra nó.

**Approach:** Thêm S26 "Chi tiết Tài khoản tiền" (màn con giữ tab cha) với bộ chuyển Ngày / Tháng / Năm, tính bằng hàm thuần mới trong `domain/reports/` từ `LedgerStore`. Thêm use case `AdjustBalance` và màn "Điều chỉnh số dư" (route gốc, ô số tiền + bàn phím) cho Chủ hộ, ghi qua `LedgerWriter` một Thu/Chi `origin = adjustment` bằng chênh lệch, vào một Danh mục hệ thống ẩn "Điều chỉnh số dư" (theo "Modified Bal." của Money Manager).

## Boundaries & Constraints

**Always:**
- **Mở S26:** chạm `account-card` ở S24 (mọi Vai trò, cả mục "Đã ẩn") → `/household/accounts/<id>`; chạm thẻ trong khối "Số dư" của Home → `/home/account/<id>`. S26 là `DestinationPage` của tab cha (S24: `AppDestination.moneyAccounts`; Home: `AppDestination.home`), tiêu đề = tên tài khoản, có nút quay lại, bottom-nav/sidebar giữ tab. Mọi kích thước dùng cùng bố cục (UX: desktop "như mobile"), nội dung rộng tối đa như các màn con khác. Chạm thẻ ở S24 không còn mở S25; S25 mở từ S26.
- **Hàm thuần `lib/domain/reports/account_detail.dart` (mới)** — mọi số tính từ `LedgerSnapshot`, không lưu (AD-11), chỉ dùng `occurredOn` (AD-9), chỉ qua `ledgerVisibility`/`balanceContribution`:
  - **Dòng tiền của tài khoản A trong một Giao dịch:** tài khoản thường → `c = balanceContribution(tx)[Owned(A)]` (cùng tiền tệ của A; gồm Chi của thẻ ghi nợ gắn với A và Chuyển khoản với Quỹ riêng của người khác); thẻ ghi nợ → số của chính phía thẻ (Thu `+amount`, Chi `−amount`, Chuyển khoản nguồn `−amount`, đích `+toAmount ?? amount`), chỉ khi Giao dịch hiện. Phân loại: Thu → `vào += c`; Chi (kể cả phí) → `ra += −c`; Chuyển khoản → `c > 0` thì `vào += c`, ngược lại `ra += −c`. Số âm giữ nguyên dấu (Chi âm làm giảm "ra", Thu âm làm giảm "vào").
  - **Số dư cuối một ngày D** = số dư ban đầu + tổng `c` của Giao dịch có `occurredOn ≤ D` (tài khoản thường). Thẻ ghi nợ không có Số dư (`null`).
  - **Khoảng:** "Tháng" là Kỳ của Hộ (`periodOf`, ngày bắt đầu 1–28; PRD FR-25 "mỗi tháng là một Kỳ"); "Năm" Y = từ ngày bắt đầu Kỳ của tháng 1 năm Y đến hết ngày trước ngày đó của năm Y+1 (ngày bắt đầu 1 → năm dương lịch); một Kỳ thuộc năm của ngày đầu Kỳ.
  - **Ngày** (một Kỳ): các ngày có Giao dịch chạm A, mới nhất trước; mỗi ngày `vào`, `ra`, Số dư cuối ngày và các dòng `BookEntry` (thứ tự như `bookDays`; phí của Chuyển khoản gắn vào dòng Chuyển khoản chỉ khi phí cũng chạm A, phí của Chuyển khoản không chạm A không thành dòng riêng; Chuyển khoản chỉ chạm A qua phí thì phí là dòng Chi riêng). Tổng của Kỳ: `vào`, `ra`, Số dư cuối Kỳ.
  - **Tháng** (một năm): các Kỳ của năm có ngày đầu ≤ hôm nay hoặc có Giao dịch chạm A, mới nhất trước; mỗi Kỳ `vào`, `ra`, Số dư cuối Kỳ. Tổng của năm như trên.
  - **Năm:** từ năm sớm nhất có Giao dịch chạm A (không có → năm nay) tới max(năm nay, năm muộn nhất có Giao dịch), mới nhất trước; mỗi năm `vào`, `ra`, Số dư cuối năm.
- **S26 (`lib/presentation/accounts/account_detail_screen.dart` mới):** trên cùng: dòng loại (như `account-card`, thẻ ghi nợ "Thẻ ghi nợ · Trừ vào <tài khoản liên kết>"), tag "Không tính vào tổng"/"Đã ẩn" nếu có, Số dư hiện tại (`accountBalance`, âm có `−` + `expenseText`; thẻ ghi nợ không có số). Chủ hộ: nút "Điều chỉnh số dư" (không có với thẻ ghi nợ) và "Sửa" (S25 `editMoneyAccount`); Người ghi, Người xem: không nút nào. Rồi `SegmentedButton` Ngày / Tháng / Năm (mặc định Ngày, Kỳ hiện tại; trạng thái chỉ trong màn). Ngày, Tháng có thanh điều hướng ‹ nhãn › (Kỳ trước/sau, năm trước/sau; không có hạn); nhãn Kỳ: ngày bắt đầu 1 → "Tháng 11/2026", khác → khoảng ngày như `homePeriodRange`. Thẻ tóm tắt của khoảng đang xem: "Tiền vào" (`+`, `incomeText`), "Tiền ra" (`−`, `expenseText`), "Số dư cuối kỳ" (thẻ ghi nợ: không có dòng này). Ngày: mỗi ngày một tiêu đề (ngày như `dayHeadingText`, vào/ra, Số dư cuối ngày) rồi `TransactionRow` (chạm → S12; tag "Điều chỉnh" đã có). Tháng/Năm: mỗi Kỳ/năm một hàng chạm được (nhãn, vào, ra, Số dư cuối) → chuyển sang Ngày tại Kỳ đó / Tháng tại năm đó. Khoảng trống → câu "Không có Giao dịch trong khoảng này". Đang tải lần đầu → skeleton/vòng tiến trình như các màn khác; tài khoản không có hoặc đã xoá → `EmptyState` "Tài khoản tiền này không còn". Mỗi hàng/tiêu đề đọc thành một câu (nhãn + "Tiền vào …, Tiền ra …, Số dư cuối …"), chỉ một nút cho mỗi hàng chạm được, cao ≥ 48dp.
- **S12 từ S26 (compact/medium):** `showTransactionDetail` khi đang ở S26 đẩy `<đường S26>/transaction/<id>` (route con mới dưới cả hai route S26, `TransactionDetailScreen(tab: tab cha)`); expanded vẫn là panel bên phải.
- **Use case `AdjustBalance` (`lib/domain/transactions/balance_adjustment.dart` mới):** vào `snapshot`, `householdId`, `accountId`, `actual: Money`, `today: CalendarDay`, `now: DateTime`, `categoryName` (theo ngôn ngữ giao diện lúc tạo). `InvalidDataFailure`, không ghi gì, khi: tài khoản không có/đã xoá/là thẻ ghi nợ; `actual` khác tiền tệ tài khoản; chênh lệch `actual − accountBalance` = 0 hoặc vượt `maxMinorAmount`. Chênh lệch > 0 → `Transaction.income`, < 0 → `Transaction.expense` với số tiền |chênh lệch|; `origin: adjustment`, `account: Owned(A)`, `occurredOn: today`, `occurredAt: now` (UTC), ghi chú trống, không tag, ID `newId()` (tiêm được). Danh mục: ID cố định `adjustmentCategoryId(householdId, kind)` = `companionId(householdId, 'adjustment-category:<kind wire>')`; không có trong snapshot → `CategoryChange.create(Category(id, name: categoryName, kind, hidden: true, sortOrder: cuối cấp cha))`; đã xoá → `CategoryChange.restore`; còn sống (kể cả đã đổi tên/bỏ ẩn) → dùng nguyên. Một lời gọi `write` gồm thao tác Danh mục (nếu có) rồi `TransactionChange.create`; `validateTransaction` phải đạt. Trả về Giao dịch đã ghi. Hàm `adjustmentDifference(snapshot, account, actual)` dùng chung cho màn và use case.
- **Màn "Điều chỉnh số dư" (`lib/presentation/accounts/balance_adjustment_screen.dart` mới):** route gốc `/money-account/adjust/:accountId` (`FullScreenPage`, ✕, không bottom-nav/sidebar), bọc `WriteAccessGate(manageAccountsAndCategories)`. `AmountFormLayout`: tên tài khoản, "Số dư hiện tại: X", `AmountInput` nhãn "Số dư thực tế" (`allowZero: true`, tone trung tính, cho phép âm bằng `−` đầu), bàn phím; khi có số hợp lệ: "Chênh lệch: +X" (`incomeText`) / "Chênh lệch: −X" (`expenseText`) — "Số dư mới" chính là số vừa nhập nên hiện ở dòng kết quả của ô; chênh lệch 0 → "Số dư đã khớp, không cần điều chỉnh." và nút tắt. Nút "Lưu" dính đáy; lưu thành công (kể cả offline) → quay về S26; lỗi → `failureMessage` (snackbar), ở lại. Đã nhập mà bấm ✕ → hộp thoại "Bỏ thay đổi?" như S25. Ngày luôn là hôm nay (UX HV-18), không có ô ngày/ghi chú.
- Chuỗi chỉ qua ARB `vi`/`en` có `@key.description`; key có placeholder → override trong `test/support/long_text_localizations.dart`. `domain/` thuần Dart (`no_double_test`), presentation không import `data/`, chỉ `lib/data/` import Firebase. Log/Analytics không có số tiền, tên tài khoản/Danh mục.

**Never:**
- Không đổi `firestore.rules`, Functions, `.github/`; không thêm package; không nâng `ledgerSchemaVersion`; không lưu Số dư/tổng; không query Firestore từ màn hình.
- Không S27 thẻ tín dụng, đa tiền tệ (Epic 7), Quỹ riêng và điều chỉnh của chủ Quỹ (D-1, Epic 6), công tắc loại Giao dịch điều chỉnh khỏi báo cáo (Epic 4), S28/xoá tài khoản (3.16), đổi S29 (Quỹ), biểu đồ tài sản ròng.
- Không đổi `ledgerVisibility`/`balanceContribution`/`bookDays`; không cho Người ghi/Người xem thấy nút Điều chỉnh/Sửa.
- Không chạy test trên `dev`/`prod`, không deploy.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Ngày | Ví 1.000.000 ban đầu; 24/11 Chi 50.000, Thu 200.000; 25/11 Chuyển khoản 100.000 Ví → Bank phí 3.300 | 25/11: ra 103.300, cuối ngày 1.046.700; 24/11: vào 200.000, ra 50.000, cuối ngày 1.150.000; tóm tắt Kỳ: vào 200.000, ra 153.300 | — |
| Phía đích | S26 của Bank với Chuyển khoản trên | 25/11 vào 100.000; dòng Chuyển khoản không có dòng phí | — |
| Hoàn tiền | Chi −30.000 vào Ví | `ra` giảm 30.000, Số dư tăng | — |
| Thẻ ghi nợ | thẻ gắn Bank, Chi 200.000 bằng thẻ | S26 thẻ: ra 200.000, không Số dư, không nút Điều chỉnh; S26 Bank: ra 200.000, Số dư giảm | — |
| Tháng / Năm | Kỳ bắt đầu ngày 25, Giao dịch 26/12/2025 | Kỳ 25/12/2025–24/1/2026 thuộc năm 2025; chạm hàng Kỳ → Ngày tại Kỳ đó | — |
| Điều chỉnh tăng | Số dư 1.046.700, nhập 1.100.000 | "Chênh lệch: +53.300 ₫"; Lưu → Thu 53.300 `origin adjustment`, Danh mục ẩn "Điều chỉnh số dư" (Thu) tạo cùng lời ghi; dòng có tag "Điều chỉnh"; Số dư = 1.100.000 | — |
| Điều chỉnh giảm / về âm | nhập −20.000 | Chi 1.066.700 `adjustment`; Số dư −20.000 (`−`, `expenseText`) | — |
| Khớp | nhập đúng Số dư | "Số dư đã khớp…", Lưu tắt | use case gọi thẳng → `InvalidDataFailure` |
| Lần sau | đã có Danh mục điều chỉnh (Chi) còn sống / đã xoá | dùng lại / khôi phục cùng ID | — |
| Quyền | Người ghi, Người xem mở S26 | xem đủ, không "Điều chỉnh số dư", không "Sửa"; mở thẳng route điều chỉnh → `WriteAccessGate` chặn | — |
| Offline | Chủ hộ điều chỉnh khi mất mạng | dòng hiện ngay ở S26 với `pending-pill`, Số dư đổi ngay | — |
| Tài khoản mất | link S26 tới ID không có/đã xoá | "Tài khoản tiền này không còn" | — |
| 200% / 360 px | vi, en | S26 (3 chế độ) và màn điều chỉnh không tràn | — |

</intent-contract>

## Code Map

- `lib/domain/reports/balances.dart` -- `accountBalance(account, snapshot)` L36 (Số dư hiện tại); khuôn cộng `balanceContribution` L12–33.
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot` (`account`, `category`, `transaction`), `ledgerVisibility` L128, `balanceContribution` L163, `_balanceKey` L202 (thẻ ghi nợ → tài khoản liên kết). Không sửa.
- `lib/domain/reports/book_days.dart` -- `BookEntry` L11, `_shownFees`, `_newestFirst` (thứ tự dòng trong ngày) — dùng lại/khuôn cho S26; không đổi hành vi `bookDays`.
- `lib/domain/period/period.dart` -- `Period`, `currentPeriod` L66, `periodOf` L93; `calendar_day.dart` `CalendarDay` (`localDateOf`, `addDays`, `compareTo`). Ngày bắt đầu Kỳ: `CurrentHousehold.periodStartDay`, Tiền chính `mainCurrency` (`lib/domain/household/household.dart` L170/L173).
- `lib/domain/transactions/transaction.dart` -- `TransactionOrigin.adjustment` L44, `validateTransaction` L194 (Thu/Chi cần `categoryId` không trống, `Owned`), `maxMinorAmount` (money.dart).
- `lib/domain/transactions/transaction_use_cases.dart` -- khuôn `RecordTransaction` L123–200 (`_newId`, `_written`), `TransactionUseCases` L389; `transfer_use_cases.dart` L176 khuôn đặt `origin`. Thêm `adjustBalance` vào bundle hoặc provider riêng.
- `lib/domain/core/ids.dart` -- `newId()` L76, `companionId` L96.
- `lib/domain/categories/category.dart` (`Category`: `hidden`, `sortOrder`, `parentId`), `category_use_cases.dart` L76–90 (tính `sortOrder` cuối một cấp — tách hàm dùng chung nếu cần); `lib/domain/ledger/ledger_writer.dart` `CategoryChange` L238 (`create`, `restore`), `LedgerOperation` L298, `write` L346.
- `lib/domain/accounts/account.dart` (`AccountType.debitCard`, `linkedAccountId`, `includeInTotal`, `hidden`, `deletedAt`, `currency` L88), `account_layout.dart` `AccountEntry` L33.
- `lib/domain/household/permissions.dart` `HouseholdPermission.manageAccountsAndCategories`; màn dùng `shownHouseholdOf(ref.watch(currentHouseholdProvider))?.can(...)` (ví dụ `money_accounts_screen.dart` L168).
- `lib/app/providers.dart` -- `appClockProvider` L405, `ledgerStateProvider` L820, `ledgerWriterProvider` L831, `transactionUseCasesProvider` L861, `appLanguageProvider` L477.
- `lib/app/router.dart` -- `AppRoutes` L49 (khuôn `editMoneyAccountPath`/`editMoneyAccount` L123–128 cho route điều chỉnh; `memberDetail` cho S26), root routes L294–344, shell L357–431 (thêm `account/:accountId` dưới tab Home, `:accountId` dưới `moneyAccounts` theo khuôn `householdMembers` L421–429, mỗi cái có con `transaction/:transactionId`).
- `lib/presentation/book/open_transaction_detail.dart` L32–80 -- chọn đường S12 theo location (thêm nhánh S26); `transaction_detail.dart` `TransactionDetailScreen` L52 (`tab` nhận thêm Home/moneyAccounts).
- `lib/presentation/accounts/money_accounts_screen.dart` L149/L234 (`onTapAccount: canManage ? _openEdit : null` → mở S26 cho mọi Vai trò), doc L51–52; `account_sections.dart` `AccountSections.onTapAccount` L157; `account_card.dart` (dòng loại, tag, `MoneyText`); `account_type_labels.dart`; `account_form_screen.dart` (hộp thoại "Bỏ thay đổi?", `FullScreenPage`, thanh Lưu).
- `lib/presentation/home/home_body.dart` L217–229 -- `AccountSections` của "Số dư" thêm `onTapAccount`.
- `lib/presentation/book/transaction_row.dart` (`TransactionRow`, `todayOf` L484), `day_group_header.dart` (`dayHeadingText` L21, khuôn tiêu đề ngày), `book_labels.dart` L124–141 (tag "Điều chỉnh" đã có), `home/period_card.dart` (khuôn thẻ tóm tắt), `book_skeleton.dart`, `common/empty_state.dart`, `common/money_text.dart`, `common/write_access_gate.dart` L29, `shell/destination_page.dart` L48 (`title`), `shell/full_screen_page.dart`.
- `lib/presentation/amount/` -- `AmountInputController(currency, allowZero: true)` L44, `AmountInput` L131, `AmountKeypad` L76, `AmountFormLayout` L42, `amount_error_message.dart`.
- ARB `lib/l10n/app_vi.arb`/`app_en.arb` -- dùng lại `bookAdjustmentTag`, `homePeriodRange`, `bookDayHeading`, `commonSave`; thêm mới (xem Tasks). `test/l10n/arb_keys_test.dart` đòi hai file cùng key.
- Test: `test/support/{book_harness,shell_harness,ledger_seed,ledger_fixtures,record_harness,long_text_localizations}.dart` (`pumpBook`, `pumpShell`, `testClock` = 2026-11-24 10:16, `income/expense(origin:)`, `typeOnKeypad`); `test/presentation/accounts/money_accounts_screen_test.dart` L345 (chủ hộ chạm thẻ → S25: đổi thành S26) và L582–603 (Người ghi/Người xem chạm thẻ không làm gì: đổi thành mở S26); `test/presentation/home/home_body_test.dart` L617–746; `test/presentation/layout_stress_test.dart` (`_layouts` L51, ca S24 L294); `test/domain/reports/{balances,book_days}_test.dart` (khuôn).
- `integration_test/app_test.dart` -- thứ tự bước L793–845, `_editHistoryAndConflict` L3565 (ảnh cuối `24d-history-not-kept` L3734), `_expectHub` L1537, `_readTransactionWhere`/`_readLedgerDocs` (đọc máy chủ).
- `docs/firebase-environments.md` -- thêm Danh mục hệ thống "Điều chỉnh số dư" (ID cố định, ẩn) nếu tài liệu liệt kê dữ liệu sổ.

## Tasks & Acceptance

**Execution:**
- `lib/domain/reports/account_detail.dart` (mới) -- dòng tiền theo tài khoản, Số dư cuối ngày, khoảng Kỳ/năm, dựng chế độ Ngày (một Kỳ), Tháng (một năm), Năm, kèm tổng của khoảng; kiểu bất biến có `==`, `toString` không có số tiền.
- `lib/domain/transactions/balance_adjustment.dart` (mới), `transaction_use_cases.dart` -- `adjustmentCategoryId`, `adjustmentDifference`, `AdjustBalance`; thêm vào `TransactionUseCases`.
- `lib/app/router.dart` -- `AppRoutes.accountDetail(tab, id)` (`/household/accounts/<id>`, `/home/account/<id>`), `balanceAdjustment(id)` (`/money-account/adjust/<id>`), các route và route con S12.
- `lib/presentation/accounts/account_detail_screen.dart`, `balance_adjustment_screen.dart` (mới) -- S26 và màn điều chỉnh như Boundaries.
- `lib/presentation/accounts/money_accounts_screen.dart`, `lib/presentation/home/home_body.dart`, `lib/presentation/book/open_transaction_detail.dart`, `transaction_detail.dart` -- mở S26, S12 dưới S26.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- Ngày/Tháng/Năm (bộ chuyển), "Tiền vào", "Tiền ra", "Số dư cuối kỳ", "Số dư cuối ngày …" (placeholder), câu đọc của hàng, "Tháng {month}/{year}", "Năm {year}", nút Kỳ/năm trước/sau, "Không có Giao dịch trong khoảng này", "Tài khoản tiền này không còn", "Điều chỉnh số dư", "Sửa", "Số dư hiện tại: {amount}", "Số dư thực tế", "Chênh lệch: {amount}", "Số dư đã khớp, không cần điều chỉnh.", tên Danh mục hệ thống "Điều chỉnh số dư"/"Balance adjustment"; `en` dịch sát nghĩa.
- `test/domain/reports/account_detail_test.dart`, `test/domain/transactions/balance_adjustment_test.dart` (mới) -- mọi dòng của I/O Matrix ở mức domain: phí nguồn/đích, Chuyển khoản chỉ chạm qua phí, hoàn tiền, thẻ ghi nợ và tài khoản liên kết, Quỹ riêng người khác, Giao dịch đã xoá/tài khoản đã xoá, ngày bắt đầu Kỳ 1 và 25, biên năm, năm trống; `AdjustBalance` tăng/giảm/về âm/khớp/vượt giới hạn/thẻ ghi nợ/tài khoản đã xoá/sai tiền tệ, Danh mục tạo mới (ẩn, đúng kind, `sortOrder`)/dùng lại/khôi phục, một lời gọi `write`, `origin` và ngày đúng; chạy trên `MemoryLedgerWriter` để kiểm Số dư sau ghi = số nhập.
- `test/presentation/accounts/account_detail_screen_test.dart`, `balance_adjustment_screen_test.dart` (mới), sửa `money_accounts_screen_test.dart`, `home_body_test.dart` -- mở từ S24/Home mọi Vai trò, ba chế độ và điều hướng, chạm hàng Tháng/Năm, S12 từ S26 (compact route, expanded panel), quyền nút, thẻ ghi nợ, trống/không còn, câu đọc; màn điều chỉnh: chênh lệch +/−/0, Lưu ghi đúng và quay về S26 có tag "Điều chỉnh", ✕ có hỏi, `WriteAccessGate` với Người ghi; golden light `account_detail_compact.png`, `balance_adjustment_compact.png` (Windows + Linux qua WSL `Ubuntu`); `layout_stress_test.dart` thêm S26 (Ngày/Tháng/Năm) và màn điều chỉnh ở 200% vi/en.
- `integration_test/app_test.dart` -- bước mới `_accountDetailAndAdjust` sau `_editHistoryAndConflict`: Hộ › Tài khoản tiền → chạm tài khoản → S26 Ngày (`25a`), Tháng (`25b`), Năm; "Điều chỉnh số dư" → nhập số mới → thấy chênh lệch (`25c`) → Lưu → S26 có dòng tag "Điều chỉnh", Số dư = số nhập (`25d`), máy chủ có Giao dịch `origin: adjustment` và Danh mục điều chỉnh `hidden: true`; Home › chạm thẻ trong "Số dư" mở S26; rồi `_expectHub`.

**Acceptance Criteria:**
- Given một Thành viên bất kỳ chạm tài khoản ở S24 hoặc khối Số dư trên Home, when S26 mở, then Ngày / Tháng / Năm hiện Giao dịch, tổng tiền vào, tổng tiền ra và Số dư cuối mỗi khoảng, khớp Số dư trên S24 ở khoảng chứa hôm nay (khi không có Giao dịch tương lai).
- Given Chủ hộ ở S26 nhập số dư thực tế khác Số dư, when Lưu, then có đúng một Giao dịch `origin = adjustment` bằng chênh lệch (Thu nếu tăng, Chi nếu giảm), dòng có tag "Điều chỉnh", Số dư bằng số đã nhập; Người ghi và Người xem không có nút này.
- Given các lệnh ở Verification, when chạy, then đều đạt; integration test Android có bước S26 và điều chỉnh đạt trên Firebase Emulator.

## Spec Change Log

## Review Triage Log

### 2026-12-02 — Review pass
- verdicts: 25 findings — high 0, medium 0, low 20, false 5, maybe-false 0
- findings:
  - `[false]` `[reject]` (blind) `AdjustBalance`/S26 không loại Quỹ — Quỹ chung "có mọi tính năng của Tài khoản tiền" (PRD L306), điều chỉnh được là đúng; tài khoản riêng (Quỹ riêng) chưa tạo được trước Epic 6, không có đường nào tới.
  - `[low]` `[patch]` (blind) Danh mục điều chỉnh và Giao dịch chung một batch: hai máy cùng tạo lần đầu offline thì batch sau bị từ chối cả Giao dịch (`_afterRefusal` chỉ nhận khi mọi write là create đã có) — đã vá: Danh mục ghi bằng lời gọi `write` riêng trước, Giao dịch lời gọi sau; test domain kiểm hai lời gọi (create/restore Danh mục trước).
  - `[low]` `[reject]` (blind) S26 báo "Tài khoản tiền này không còn" khi tải Hộ/sổ lỗi — hiếm, cùng cách các màn sổ khác xử lý `null`; vá cần thêm nhánh trạng thái lỗi.
  - `[low]` `[patch]` (blind) "Năm" thiếu năm nay khi mọi Giao dịch ở năm sau — đã vá: `firstYear = min(năm nay, năm sớm nhất)`; test "chỉ Giao dịch năm sau" ra 2027 và 2026.
  - `[false]` `[reject]` (blind) Bỏ dòng phí khi Chuyển khoản ngoài khoảng/không phải phí được gắn — phí luôn cùng `occurredOn` với Chuyển khoản (`transfer_use_cases.dart` L168, L325) và ID phí cố định (`transferFeeId`), nên một Chuyển khoản chỉ có một phí cùng ngày.
  - `[false]` `[reject]` (blind) "Tiền ra" âm hiện `+` màu Thu — đúng quy ước sẵn có của `PeriodCard` (Chi âm vì hoàn tiền hiện `+`, như Thu); không phải lỗi.
  - `[low]` `[patch]` (blind) Số dư cuối ngày/cuối Kỳ âm không có màu `expense-text` (EXPERIENCE L199) — đã vá trong `_DayHeading`/`_RangeRow`; widget test kiểm màu âm và dương.
  - `[low]` `[reject]` (blind) S26 quét cả sổ mỗi lần build — quy mô ≤ 5.000 Giao dịch/năm, vài chục hàng × n vẫn nhỏ; vá cần cache/tổng luỹ kế.
  - `[low]` `[reject]` (blind) `AppRoutes.accountDetail` đổi mọi tab khác Home thành S24, `isAccountDetailPath` không có unit test — chỉ hai nơi gọi, đều đúng tab; đường S12 dưới S26 đã có widget test compact/Home.
  - `[low]` `[patch]` (blind) Màn điều chỉnh mở bằng link rồi Lưu chưa có test — cùng gốc dòng verification-gap thứ hai; đã thêm test.
  - `[low]` `[reject]` (blind) Chênh lệch vượt `maxMinorAmount` không báo trên màn — cần số dư cỡ 10^15 đồng, không gặp thực tế; vá cần nhánh mới.
  - `[low]` `[reject]` (blind) Nhãn en "Month 11/2026" chưa tự nhiên — chuỗi en là `[ASSUMPTION]` của UX, hiểu được; đổi định dạng theo locale là mở rộng.
  - `[low]` `[patch]` (edge) Hai máy cùng tạo Danh mục điều chỉnh lần đầu — cùng gốc dòng blind thứ hai.
  - `[low]` `[reject]` (edge) Khôi phục Danh mục đã xoá > 30 ngày bị Rules từ chối — app không có thao tác xoá Danh mục (3.6 chỉ ẩn); sau bản vá chỉ batch Danh mục bị từ chối, Giao dịch vẫn lên.
  - `[low]` `[reject]` (edge) Chênh lệch vượt giới hạn, Lưu vẫn bật — cùng dòng blind thứ mười một.
  - `[low]` `[patch]` (edge) "Năm" bỏ năm nay — cùng gốc dòng blind thứ tư.
  - `[low]` `[reject]` (edge) Màn điều chỉnh quay vòng mãi khi provider lỗi — hiếm, giống form S25; vá cần nhánh lỗi.
  - `[low]` `[reject]` (edge) S26 báo tài khoản không còn khi tải lỗi — cùng dòng blind thứ ba.
  - `[low]` `[patch]` (edge) AC "đúng một Giao dịch điều chỉnh" có thể hỏng khi Danh mục bị từ chối cùng batch — cùng gốc dòng blind thứ hai.
  - `[low]` `[patch]` (verification-gap) Nhánh thẻ ghi nợ Thu/Chuyển khoản đi/đến của `_cardSide` chưa có test — đã thêm test domain (vào/ra theo ngày và Kỳ, `closingBalance == null`, ba dòng).
  - `[low]` `[patch]` (verification-gap) Lưu khi mở bằng link (`canPop()` false) chưa có test — đã thêm test: bắt đầu ở `/money-account/adjust/<id>`, Lưu → `/household/accounts/<id>`, máy chủ có Giao dịch `adjustment`.
  - `[low]` `[defer]` (verification-gap) Nhãn đọc "Số dư thực tế" của `AmountInput` chưa có test semantics — hoãn theo đề xuất của lớp review (ghi ở `deferred`).
  - `[false]` `[reject]` (intent) "Chỉ Chủ hộ" chỉ ở giao diện, Rules không chặn `origin = adjustment` — AC nói "Người ghi và Người xem không có nút này" (bề mặt giao diện); spine không có ràng buộc `origin`, quyết định ở Design Notes.
  - `[false]` `[reject]` (intent) Thẻ ghi nợ không có "Số dư cuối" — thẻ không có Số dư riêng (FR-7, `balanceContribution` tính vào tài khoản liên kết, S24 cũng không hiện số).
  - `[low]` `[reject]` (intent) Thành viên không phải Chủ hộ xem S26 không được kiểm trên Emulator — đọc dùng Rules sẵn có (không đổi), widget test phủ mọi Vai trò.

## Design Notes

- **Danh mục hệ thống ẩn "Điều chỉnh số dư":** Thu/Chi bắt buộc có Danh mục (AD-8, `validateTransaction`), tài liệu không chỉ định Danh mục nào; Money Manager ghi điều chỉnh vào nhãn riêng "Modified Bal.", không chọn được khi ghi thường. ID cố định theo Hộ + loại (AD-7, UUID v5) nên hai máy cùng tạo chỉ ra một document (`create` trùng ID xác định → writer coi là thành công); `hidden: true` để không có trong bộ chọn, nhưng vẫn có tên ở Sổ/báo cáo và Chủ hộ thấy nó trong mục "Đã ẩn" của Danh mục. Chỉ Chủ hộ ghi được Danh mục — khớp với nút chỉ dành cho Chủ hộ.
- **Không đổi Rules:** spine không có ràng buộc `origin`; "chỉ Chủ hộ" của FR-8 là quy tắc giao diện (HV-18), Người ghi vẫn sửa được Giao dịch điều chỉnh như mọi Giao dịch.
- **"Tháng" = Kỳ, "Năm" theo Kỳ:** PRD định nghĩa tháng là Kỳ (FR-24/25) và Money Manager theo ngày bắt đầu tháng; ngày bắt đầu 1 cho ra tháng/năm dương lịch.
- **Số dư hiện tại = `accountBalance` (luỹ kế, kể cả Giao dịch ngày tương lai)** để khớp S24; điều chỉnh tính chênh lệch so với chính số này.
- **Route S26 dưới tab mở nó** (UX: "bottom-nav giữ tab cha"), S12 lồng dưới S26 để Back về đúng S26.

```dart
// Dòng tiền của một Giao dịch cho tài khoản A (tài khoản thường).
final c = balanceContribution(tx, snapshot)[AccountRef.owned(a.id)];
if (c == null || c.currency != a.currency) return null;
return switch (tx) {
  Income() => (inflow: c.minor, outflow: 0),
  Expense() => (inflow: 0, outflow: -c.minor),
  Transfer() => c.minor > 0 ? (inflow: c.minor, outflow: 0) : (inflow: 0, outflow: -c.minor),
};
```

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') <file mới chưa track>` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm golden Windows); golden Linux tạo/kiểm trong WSL `Ubuntu` (Flutter 3.50.1) bằng `flutter test --update-goldens <file>` rồi chạy lại.
- `npm --prefix functions run lint` và `npm --prefix functions run build` -- expected: đạt (không đổi Functions).
- Emulator đang chạy sẵn (không chạy `emulators:exec`/`emulators:start`): `npm --prefix functions test` và `npm --prefix test/rules test` -- expected: fail 0.
- Emulator đang chạy sẵn, Android emulator: `flutter test integration_test --flavor dev` -- expected: đạt, gồm bước S26 và điều chỉnh số dư.

## Auto Run Result

Status: done

**Tóm tắt:** S26 "Chi tiết Tài khoản tiền" mở từ S24 (mọi Vai trò, `/household/accounts/<id>`) và từ khối "Số dư" trên Home (`/home/account/<id>`), giữ tab cha. Bộ chuyển Ngày / Tháng (Kỳ của Hộ) / Năm hiện Giao dịch, Tiền vào, Tiền ra và Số dư cuối từng ngày/Kỳ/năm, tính bằng hàm thuần từ `LedgerStore` qua `balanceContribution`/`ledgerVisibility`; S12 mở dưới S26. Chủ hộ có "Điều chỉnh số dư" (màn gốc `/money-account/adjust/<id>`, ô số tiền + bàn phím, "Chênh lệch: ±X", khớp thì tắt Lưu) và "Sửa" (S25); Lưu ghi một Thu/Chi `origin = adjustment` bằng chênh lệch, ngày hôm nay, vào Danh mục hệ thống ẩn "Điều chỉnh số dư" theo loại (ID UUID v5 cố định theo Hộ; tạo/khôi phục trong một lời ghi riêng trước Giao dịch). Dòng có tag "Điều chỉnh" sẵn có.

**File thay đổi:**
- `lib/domain/reports/account_detail.dart` (mới) — dòng tiền theo tài khoản, khoảng Kỳ/năm, chế độ Ngày/Tháng/Năm.
- `lib/domain/transactions/balance_adjustment.dart` (mới), `transaction_use_cases.dart` — `AdjustBalance`, `adjustmentCategoryId`, `adjustmentDifference`.
- `lib/domain/categories/category_use_cases.dart` — `nextCategoryOrder` công khai; `lib/domain/reports/book_days.dart` — `shownFeesOf`, `compareRowsNewestFirst` công khai (hành vi không đổi).
- `lib/presentation/accounts/account_detail_screen.dart`, `balance_adjustment_screen.dart` (mới) — S26 và màn điều chỉnh.
- `lib/app/router.dart` — route S26 (dưới Home và Tài khoản tiền, mỗi cái có S12 con), route điều chỉnh.
- `lib/presentation/accounts/money_accounts_screen.dart`, `home/home_body.dart`, `book/open_transaction_detail.dart`, `book/transaction_detail.dart`, `amount/amount_input.dart` (`label` tuỳ chọn) — mở S26, S12 dưới S26.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` — chuỗi mới.
- `docs/firebase-environments.md` — Danh mục điều chỉnh hệ thống.
- Test: `test/domain/reports/account_detail_test.dart`, `test/domain/transactions/balance_adjustment_test.dart`, `test/presentation/accounts/{account_detail_screen,balance_adjustment_screen}_test.dart` (mới, golden Windows + Linux), sửa `money_accounts_screen_test.dart`, `account_form_screen_test.dart`, `home_body_test.dart`, `layout_stress_test.dart`; `integration_test/app_test.dart` bước `_accountDetailAndAdjust` (ảnh `25a`–`25d`).

**Review:** 25 phát hiện — vá 7 nhóm (đều low): tách lời ghi Danh mục khỏi Giao dịch (hai máy cùng tạo lần đầu), "Năm" luôn có năm nay, Số dư cuối âm màu `expense-text`, test nhánh thẻ ghi nợ, test Lưu khi mở bằng link (và test offline thêm ở bước 3). Hoãn 1: test semantics nhãn "Số dư thực tế". Bác bỏ (lý do trong Review Triage Log): Quỹ chung điều chỉnh được (PRD), phí luôn cùng ngày Chuyển khoản, quy ước dấu "Tiền ra" âm như `PeriodCard`, trạng thái lỗi tải hiếm, hiệu năng ở quy mô hiện tại, chênh lệch vượt giới hạn không thực tế, nhãn en, khôi phục Danh mục > 30 ngày không có đường tới, owner-only chỉ ở giao diện (quyết định spec), thẻ ghi nợ không có Số dư (FR-7), quyền xem trên Emulator.

**Follow-up review:** `false` — bản vá: high 0, medium 0, low 7.

**Xác minh:**
- `dart format` (theo lô) exit 0; `flutter analyze` No issues; `check_imports` OK.
- `flutter test`: 2788 đạt, 1 bỏ qua (có từ trước); golden Linux trong WSL `Ubuntu`: accounts/home/book đạt.
- `npm --prefix functions run lint`/`build` đạt; trên Emulator đang chạy: Functions 311/311, Rules 255/255 (một lần chạy đầu lỗi 500 của Emulator ở `clearFirestore`, chạy lại đạt).
- Android `emulator-5554`: `flutter test integration_test --flavor dev` 51/51 đạt, gồm bước S26 và điều chỉnh số dư.

**Rủi ro còn lại:** chưa chạy `/security-review` và E2E web (pipeline chạy sau); "chỉ Chủ hộ" của điều chỉnh chỉ ở giao diện (Rules không kiểm `origin`); Danh mục ẩn "Điều chỉnh số dư" hiện trong mục "Đã ẩn" của Danh mục với Chủ hộ.
