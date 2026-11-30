---
title: 'Story 3.1: Lõi domain tiền, ngày và Giao dịch'
type: 'feature'
created: '2026-11-30'
status: 'done'
baseline_revision: '8ce2080a271d1538db4aeaf72a1d74f404c9662d'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/planning-artifacts/architecture/architecture-our-money-management-2026-11-25/ARCHITECTURE-SPINE.md'
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: ['oversized']
deferred:
  - summary: >-
      Thẻ ghi nợ chưa được kiểm tra liên kết: thiếu linkedAccountId, liên kết tới chính nó hoặc tới thẻ ghi nợ khác, khác tiền tệ với tài khoản liên kết, số dư ban đầu khác 0, Chuyển khoản giữa thẻ và chính tài khoản liên kết.
    evidence: |-
      _balanceKey chỉ đi một bước và account.dart không có kiểm tra nào; balances.dart bỏ qua mục góp khác tiền tệ nên Giao dịch của thẻ khác tiền tệ rơi khỏi mọi số dư; số dư ban đầu của thẻ vẫn thành số dư riêng của thẻ. Theo epics, quy tắc thẻ ghi nợ thuộc Story 3.4 ("thẻ ghi nợ phải gắn một tài khoản ngân hàng liên kết", "kiểm bằng test của balanceContribution"), nên Story 3.4 cần thêm kiểm tra Account và test.
    location: >-
      lib/domain/ledger/ledger_rules.dart (_balanceKey); lib/domain/accounts/account.dart
    severity: low
  - summary: >-
      Khi xoá thẻ ghi nợ, hoặc khi tài khoản liên kết đã bị xoá hay không có trong snapshot, số dư của tài khoản ngân hàng liên kết đổi theo hoặc mục góp bị mất.
    evidence: |-
      ledgerVisibility xét trạng thái xoá của chính thẻ: thẻ D bị xoá thì Chi của D thành accountDeleted, nên Số dư của N (còn dùng) tăng lên, trái với mục đích "Số dư các tài khoản khác không đổi khi xoá" của FR-7. Thẻ còn dùng mà N đã xoá thì Giao dịch vẫn hiện nhưng góp vào N; N không có trong snapshot thì mục góp đi vào một ID mà accountBalances bỏ qua. Cách đúng là [ASSUMPTION] trong PRD, cần kiểm trên Money Manager; Story 3.16 (xoá/khôi phục Tài khoản tiền) và Story 3.4 phải chốt cách xử lý và thêm test.
    location: >-
      lib/domain/ledger/ledger_rules.dart:72-91, 146-155
    severity: medium
  - summary: >-
      Nhánh "giữ tiền tệ của tài khoản" khi hai phía cùng khoá chỉ được test theo một thứ tự.
    evidence: |-
      ledger_rules_test 'two sides on the same key keep the account currency' chỉ có mục khác tiền tệ đứng trước; nếu thay nhánh bằng "phía sau thắng" thì test vẫn qua. Cần thêm test thứ tự ngược (N bằng VND chuyển sang thẻ D liên kết với N, toAmount bằng USD) khi Story 3.4 hoặc Epic 7 làm thẻ ghi nợ và đa tiền tệ.
    location: >-
      lib/domain/ledger/ledger_rules.dart:114-125
    severity: low
---

<intent-contract>

## Intent

**Problem:** Epic 3 cần một lõi domain thuần Dart cho tiền, ngày lịch, Kỳ/tuần và hình dạng Giao dịch/Tài khoản tiền; hiện chỉ có `Money`, `currentPeriod` và helper định dạng, chưa có quy đổi tỷ giá, ngày `occurred_on`, entity Giao dịch, quy tắc hiện/ẩn và số dư.

**Approach:** Thêm (không UI, không Firestore) các kiểu và hàm thuần trong `lib/domain/`: hàm quy đổi tỷ giá half-even tự viết, kiểu `CalendarDay` cho `occurred_on` cùng hàm Kỳ/tuần, entity freezed sealed `Transaction`/`AccountRef`/`Account`, cặp hàm duy nhất `ledgerVisibility`/`balanceContribution` và hàm số dư tính từ chúng, kèm test đơn vị và một test cấm `double` trong `lib/domain/`.

## Boundaries & Constraints

**Always:**
- Tiền = `Money(minor, currency)` có sẵn; số chữ số lẻ chỉ qua `minorDigitsOf`. Tỷ giá là `String` thập phân (`fx_to_main`, `to_fx_to_main`); quy đổi chỉ qua **một** hàm công khai ở `lib/domain/money/`, tính chính xác bằng số nguyên lớn (BigInt hoặc package `decimal` đã ghim), làm tròn half-even tự viết (không dùng `Decimal.round`, không `double`).
- Ngày lịch chỉ từ `occurredOn` (`CalendarDay`, chuỗi `YYYY-MM-DD`); `occurredAt` (UTC) chỉ để sắp xếp. Mọi hàm Kỳ/tuần nhận `CalendarDay`, không nhận `DateTime` của Giao dịch.
- Entity bất biến bằng freezed (`@freezed`, factory union), không JSON (DTO là việc của Story 3.2). Enum có `wireName` `snake_case` + `fromWire` theo mẫu `HouseholdRole`.
- Lỗi trả `Result<T, Failure>` có sẵn (`InvalidDataFailure`); ID dùng `newId()`/`companionId()` có sẵn — không định nghĩa lại.
- Mọi câu hỏi "Giao dịch có hiện không / góp gì vào số dư" chỉ đi qua `ledgerVisibility` / `balanceContribution`; số dư luôn tính, không có trường số dư trên entity.
- `lib/domain/` chỉ import Dart thuần + `meta`/`freezed_annotation`/`decimal`/`uuid`/`intl` (đã có `tool/check_imports.dart`). Tên, comment, test bằng tiếng Anh đơn giản.

**Never:**
- Không UI, ARB, provider, DTO, Firestore, Rules, `LedgerWriter`/`LedgerStore` (Story 3.2/3.3); không entity Danh mục, nhóm, Mẫu; không tổng tài sản/"Tính vào tổng", đa tiền tệ giao diện, thẻ tín dụng (Epic 4/7).
- Không suy `occurredOn` từ `occurredAt` (trừ `CalendarDay.localDateOf` cho lúc tạo bằng "bây giờ"). Không trường Quỹ trên Giao dịch; không `categoryId` trên Chuyển khoản. Không sửa hành vi hiện có của `currentPeriod`, `formatMoney`, `parseMoneyInput`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Quy đổi 2→0 chữ số lẻ | 150050 USD, rate `"25000.5"`, sang VND | `Money(37513250, 'VND')` (37.513.250,25 → half-even) | — |
| Half-even đúng nửa | kết quả chính xác 2,5 / 3,5 / −2,5 đơn vị nhỏ | 2 / 4 / −2 | — |
| Quy đổi 0→2 chữ số lẻ | 25000 VND, rate `"0.00004"`, sang USD | `Money(100, 'USD')` | — |
| Cùng tiền tệ | 500 VND → VND, rate bất kỳ | trả nguyên `amount` | — |
| Tỷ giá sai | `""`, `"-1"`, `"0"`, `"1e3"`, `"1,5"`, `"abc"` | — | `Err(InvalidDataFailure())` |
| Tràn | kết quả vượt ±`maxMinorAmount` | — | `Err(InvalidDataFailure())` |
| `CalendarDay.tryParse` | `"2026-02-29"`, `"2026-2-1"`, `"2026-13-01"` | `null`; `"2028-02-29"` hợp lệ | trả `null`, không ném |
| Tuần | 2026-11-29 (Chủ nhật), đầu tuần Thứ Hai | 2026-11-23; đầu tuần Chủ nhật → 2026-11-29 | — |
| Kỳ | 2026-11-04, ngày bắt đầu 5 | Kỳ 2026-10-05 → 2026-11-04 | — |
| Thu/Chi số âm | Chi −25.000 VND vào TK A | góp +25.000 cho A | — |
| Chuyển khoản + phí | CK 2.000.000 A→B, phí Chi 3.300 (`feeOf` = CK) | A −2.003.300, B +2.000.000 | — |
| CK khác tiền tệ | 100 USD A(USD) → B(VND), `toAmount` 2.500.000 VND | A −100 USD, B +2.500.000 VND | — |
| TK đã xoá | Thu/Chi của A đã xoá; CK A(xoá)→B | Thu/Chi: `accountDeleted`, góp rỗng; CK: `shown`, B vẫn nhận | — |
| CK hai phía đã xoá | A, B đều xoá | `accountDeleted`, góp rỗng | — |
| Phí của CK đã xoá | CK có `deletedAt`, phí chưa | phí `deleted`, góp rỗng | — |
| Thẻ ghi nợ | Chi 50.000 trên thẻ D (`linkedAccountId` = ngân hàng N) | góp −50.000 cho N, không cho D | — |
| TK ẩn | Thu vào TK `hidden` | vẫn `shown`, vẫn tính số dư | — |
| Quỹ riêng người khác | CK A → `PrivateFundOf(m2)` | `shown`; A trừ, góp cho khoá `PrivateFundOf(m2)` | — |

</intent-contract>

## Code Map

- `lib/domain/money/money.dart` -- `Money`, `minorDigitsOf` (VND 0, còn lại 2). Giữ nguyên; tái dùng.
- `lib/domain/money/money_format.dart` -- `maxMinorAmount`, `_powerOfTen` (private, viết lại cục bộ nếu cần). Không sửa.
- `lib/domain/period/period.dart` -- `Period` (start/end là UTC midnight), `currentPeriod({startDay, today})` dùng ở `lib/presentation/home/home_body.dart:60`. Chỉ thêm, không đổi hành vi.
- `lib/domain/core/result.dart`, `lib/domain/core/failure.dart` -- `Ok`/`Err`, `InvalidDataFailure`. Tái dùng.
- `lib/domain/core/ids.dart` -- `newId()` (UUID v7), `companionId(primaryId, role)` (UUID v5, ví dụ role `fee`). Tái dùng, không thêm helper ID.
- `lib/domain/household/household.dart:1-55` -- mẫu enum `wireName`/`fromWire` và style `const new(...)` (Dart 3.14). `defaultPeriodStartDay`, `isPeriodStartDay` đã có ở `household/`.
- `lib/domain/ledger/.gitkeep`, `lib/domain/reports/.gitkeep` -- thư mục trống chờ file mới (xoá `.gitkeep` khi thêm file).
- `tool/check_imports.dart` -- đã cấm Flutter/Firebase trong `lib/domain/`; không cần sửa.
- `pubspec.yaml` -- đã có `freezed_annotation` 3.1.0, `freezed` 4.0.3, `build_runner` 2.17.1, `decimal` 3.2.7. Chưa file nào trong `lib/` dùng freezed: đây là lần đầu; `*.freezed.dart` đã trong `.gitignore`, `analysis_options.yaml` đã exclude.
- `test/domain/period/period_test.dart`, `test/domain/money/money_format_test.dart` -- mẫu test (`flutter_test`, `group`/`test`).

## Tasks & Acceptance

**Execution:**
- `lib/domain/money/fx.dart` -- thêm `bool isValidRate(String)` (chuỗi `^[0-9]+(\.[0-9]+)?$`, > 0) và hàm duy nhất `Result<Money, Failure> convertMoney(Money amount, {required String rate, required String toCurrency})`: rate = số đơn vị lớn tiền đích cho 1 đơn vị lớn tiền nguồn; nhân chính xác, chỉnh số mũ `minorDigitsOf(to) − minorDigitsOf(from)`, half-even đối xứng cho số âm; cùng tiền tệ trả nguyên `amount`; rate sai hoặc tràn `maxMinorAmount` → `Err(InvalidDataFailure())` -- AD-10.
- `lib/domain/period/calendar_day.dart` -- `CalendarDay` bất biến, so sánh được: `tryParse` (strict `YYYY-MM-DD`, ngày có thật), `localDateOf(DateTime)` (ngày theo giờ máy, chỉ dùng lúc tạo bằng "bây giờ"), `toString()`/`iso` = `YYYY-MM-DD`, `weekday`, `addDays`, `utcMidnight` -- AD-9.
- `lib/domain/period/period.dart` -- thêm `defaultWeekStartDay = DateTime.monday`, `Period periodOf(CalendarDay day, {required int startDay})` (ủy quyền `currentPeriod`), `bool Period.contains(CalendarDay)`, `CalendarDay weekStartOf(CalendarDay day, {int weekStartDay = defaultWeekStartDay})` -- FR-23, AD-9.
- `lib/domain/transactions/account_ref.dart` -- freezed sealed `AccountRef.owned(accountId)` = `Owned` | `AccountRef.privateFundOf(membershipId)` = `PrivateFundOf` -- AD-4.
- `lib/domain/accounts/account.dart` -- enum `AccountType` (`cash`, `bank`, `debit_card`, `e_wallet`, `fund`); freezed sealed `AccountVisibility.shared()` | `.private(membershipId)`; freezed `Account` (`id`, `name`, `type`, `initialBalance: Money`, getter `currency`, `visibility`, `groupId?`, `linkedAccountId?` cho thẻ ghi nợ, `includeInTotal` mặc định `true`, `hidden` mặc định `false`, `deletedAt?`). Không trường số dư -- FR-7, AD-4, AD-11.
- `lib/domain/transactions/transaction.dart` -- enum `TransactionKind` (`income|expense|transfer`), `TransactionOrigin` (`normal`, `adjustment`, `fee`, `recurring`, `copy`, `import`); freezed sealed `Transaction` với `.income`/`.expense` (`account: AccountRef`, `categoryId`; `feeOf?` chỉ trên `.expense`) và `.transfer` (`from`, `to: AccountRef`, `toAmount: Money?`, `toFxToMain: String?`, không `categoryId`); trường chung `id`, `amount: Money`, `occurredOn: CalendarDay`, `occurredAt: DateTime` (UTC), `note` (mặc định `''`), `tags: List<String>` (mặc định rỗng), `origin` (mặc định `normal`), `fxToMain: String?`, `createdBy`, `createdAt`, `updatedBy`, `editedAt`, `deletedAt?`; getter `kind`. Thêm `int compareByOccurrence(a, b)` (`occurredOn`, rồi `occurredAt`, rồi `id`) và `Result<Transaction, Failure> validateTransaction(Transaction)` (xem Design Notes) -- AD-8, FR-14.
- `lib/domain/ledger/ledger_rules.dart` -- `LedgerSnapshot` (tra `Account`/`Transaction` theo id từ danh sách bất kỳ); enum `LedgerVisibility { shown, deleted, accountDeleted }` + `isShown`; `LedgerVisibility ledgerVisibility(Transaction, LedgerSnapshot)`; `Map<AccountRef, Money> balanceContribution(Transaction, LedgerSnapshot)` (rỗng khi không `shown`; cộng dồn khi hai phía trùng khoá) -- AD-11, FR-7, FR-13, FR-14.
- `lib/domain/reports/balances.dart` -- `Map<String, Money> accountBalances(LedgerSnapshot)` cho mọi Tài khoản tiền trong snapshot = `initialBalance` + tổng `balanceContribution` vào `Owned(id)` cùng tiền tệ (khác tiền tệ thì bỏ qua); `Money accountBalance(Account, LedgerSnapshot)` -- FR-7, AD-2, AD-11.
- `test/domain/money/fx_test.dart`, `test/domain/period/calendar_day_test.dart`, `test/domain/period/period_test.dart` (thêm group), `test/domain/transactions/transaction_test.dart`, `test/domain/ledger/ledger_rules_test.dart`, `test/domain/reports/balances_test.dart` -- phủ mọi dòng của I/O Matrix và các quy tắc ở Design Notes.
- `test/domain/no_double_test.dart` -- đọc mọi `lib/domain/**/*.dart` (kể cả file sinh), bỏ comment, fail nếu còn `\bdouble\b` hoặc `toDouble(`, liệt kê file:dòng -- AD-10 "không double, có kiểm".

**Acceptance Criteria:**
- Given `lib/domain/`, when chạy `flutter test test/domain/no_double_test.dart`, then test đạt; thêm một khai báo `double x` vào một file domain thì test fail và chỉ ra file:dòng.
- Given entity `Transaction`, when tạo `.transfer`, then không có tham số `categoryId`/`feeOf` (lỗi biên dịch nếu truyền); `switch` trên `Transaction` và `AccountRef` là exhaustive với đúng 3 và 2 nhánh.
- Given `validateTransaction`, when Chuyển khoản có `from == to`, amount ≤ 0, `toAmount` cùng tiền tệ với `amount` hoặc chỉ có một trong `toAmount`/`toFxToMain`, `origin == fee` mà không phải Chi có `feeOf` (hoặc ngược lại), Thu/Chi có `PrivateFundOf`, `categoryId` rỗng, tag rỗng, hay tỷ giá sai, then trả `Err(InvalidDataFailure())`; Giao dịch hợp lệ trả `Ok` chính nó.
- Given danh sách Giao dịch cùng `occurredOn`, when sắp bằng `compareByOccurrence`, then thứ tự theo `occurredAt` rồi `id`, và một `occurredAt` lệch sang ngày UTC khác không đổi ngày nhóm.
- Given toàn bộ thay đổi, when chạy các lệnh ở Verification, then tất cả đạt.

## Spec Change Log

## Review Triage Log

### 2026-11-30 — Review pass
- verdicts: 50 findings — high 0, medium 2, low 38, false 10, maybe-false 0
- findings:
  - `[low]` `reject` BH: add() trong balanceContribution bỏ một khoản khi hai phía cùng khoá khác tiền tệ — chỉ xảy ra với thẻ ghi nợ liên kết cùng tài khoản và hai tiền tệ khác nhau; muốn sửa phải đổi kiểu trả về; hiếm gặp.
  - `[low]` `reject` BH: accountBalances lặng lẽ bỏ mục góp khác tiền tệ — làm đúng như spec chốt; chỉ xảy ra với Giao dịch sai hình dạng mà chưa có nơi ghi nào tạo ra; kiểm tiền tệ theo tài khoản thuộc use case ghi (3.8/3.9).
  - `[low]` `reject` BH: validateTransaction không kiểm liên kết (tiền tệ so với tài khoản, phí thuộc nguồn, feeOf trỏ tới Chuyển khoản, ID phí) — cần thêm API kiểm tra theo snapshot; use case ghi của 3.8/3.9 dựng Giao dịch từ chính tài khoản đó; hiện chưa có nơi ghi nào.
  - `[low]` `defer` BH: Account không có kiểm tra (thẻ ghi nợ thiếu liên kết, liên kết sai, số dư ban đầu của thẻ, tên trống) — quy tắc thẻ ghi nợ và form tài khoản thuộc Story 3.4; đã ghi vào deferred.
  - `[medium]` `defer` BH: _balanceKey không xét trạng thái của tài khoản liên kết (đã xoá, không có trong snapshot) — Story 3.4/3.16 sở hữu; đã ghi vào deferred.
  - `[false]` `reject` BH: phí của Chuyển khoản từ tài khoản đã xoá bị ẩn trong khi Chuyển khoản vẫn hiện — đúng quy tắc: phí là Chi của nguồn, mà Thu/Chi của tài khoản đã xoá bị ẩn (FR-7); số dư của B không đổi.
  - `[false]` `reject` BH: TransactionOrigin thiếu `ai` và không có giá trị dự phòng cho giá trị lạ — AC của 3.1 liệt kê đúng sáu origin; AI là P3; giữ giá trị lạ là việc của DTO ở 3.2 ("giữ trường lạ").
  - `[low]` `reject` BH: mã tiền tệ không được kiểm (`'vnd'` thành 2 chữ số lẻ) — minorDigitsOf có từ trước; mã tiền tệ chỉ đến từ danh sách chọn sẵn; sửa là thêm kiểm tra ở nhiều chỗ.
  - `[low]` `reject` BH: tỷ giá dài bao nhiêu cũng được nhận — chỉ một Thành viên cố ý mới tạo được; giới hạn kích thước thuộc Rules/DTO ở 3.2.
  - `[low]` `reject` BH: weekStartOf/periodOf chỉ kiểm đầu vào bằng assert — cùng cách làm với currentPeriod có sẵn; cài đặt được kiểm khi đọc (isPeriodStartDay); ngày đầu tuần chưa có nơi gọi.
  - `[low]` `reject` BH: CalendarDay năm > 9999 hoặc âm thì iso/tryParse không đọc lại được — không đường nào trong app tạo ra những năm đó.
  - `[low]` `patch` BH: test no-double bỏ sót `int / int`, `num`, số thập phân viết thẳng — đã sửa: làm trống nội dung chuỗi, bắt thêm `num`, phép chia `/` (trừ `~/`), số thập phân viết thẳng, có test cho từng mẫu.
  - `[low]` `reject` BH: stripComments đọc lệch khi có dấu nháy lồng trong `${...}` — hiếm; sửa là thêm trình phân tích chuỗi lồng nhau.
  - `[low]` `patch` BH: test localDateOf không thể fail — gộp với VG-1; đã thêm khẳng định khứ hồi `.toUtc()`.
  - `[low]` `reject` BH: accountBalance lặp lại logic, O(A·T) — chưa có nơi gọi; có test giữ hai hàm cho ra cùng kết quả.
  - `[low]` `reject` BH: validateTransaction bỏ qua id/createdBy rỗng, occurredAt không UTC, tag trùng — ID và giờ do app tạo; sửa là thêm nhiều kiểm tra cho trạng thái không xảy ra.
  - `[low]` `reject` BH: thiếu test (periodOf đúng ngày bắt đầu, Kỳ qua năm mới, CK khác tiền tệ thiếu toAmount, thẻ có tài khoản liên kết đã xoá) — đúng ngày bắt đầu và qua năm mới đã có test currentPeriod; các trường hợp còn lại thuộc mục bị bác hoặc hoãn.
  - `[low]` `patch` EC: amount −2^63 thì abs() tràn và validateTransaction trả Ok — đã sửa bằng so sánh khoảng tường minh và thêm test.
  - `[medium]` `defer` EC: xoá thẻ ghi nợ D làm Chi của D rơi khỏi Số dư của N còn dùng — gộp với mục _balanceKey; Story 3.4/3.16.
  - `[low]` `defer` EC: thẻ còn dùng, N đã xoá — Giao dịch vẫn hiện nhưng góp vào tài khoản đã xoá — gộp như trên.
  - `[low]` `defer` EC: linkedAccountId trỏ tới tài khoản không có trong snapshot — mục góp bị mất — gộp như trên.
  - `[low]` `defer` EC: thẻ liên kết tới thẻ khác hoặc chính nó — gộp với mục kiểm tra Account; Story 3.4.
  - `[low]` `defer` EC: thẻ khác tiền tệ với tài khoản liên kết — gộp với mục kiểm tra Account; Story 3.4.
  - `[low]` `defer` EC: thẻ có số dư ban đầu khác 0 — gộp với mục kiểm tra Account; Story 3.4.
  - `[low]` `reject` EC: hai phía cùng khoá khác tiền tệ thì bỏ một khoản — trùng BH-1.
  - `[low]` `reject` EC: tổng chạy vượt maxMinorAmount — cần số dư trên 9×10^15 đồng; không thực tế.
  - `[low]` `defer` EC: Chuyển khoản giữa thẻ và chính tài khoản liên kết — gộp với mục kiểm tra Account; Story 3.4.
  - `[low]` `reject` EC: id/createdBy rỗng, feeOf bằng chính id — ID do app tạo; phí trỏ tới chính nó vô hại (bị xét `deletedAt` trước).
  - `[low]` `reject` EC: currency của amount/toAmount không phải mã ISO — trùng BH-8.
  - `[low]` `reject` EC: occurredAt/createdAt không phải UTC — trùng BH-16; compareByOccurrence so sánh thời điểm nên vẫn đúng.
  - `[low]` `reject` EC: convertMoney nhận toCurrency không hợp lệ — trùng BH-8.
  - `[false]` `reject` EC: startDay ngoài 1–28 trong bản release — currentHouseholdFrom chỉ nhận ngày hợp lệ (isPeriodStartDay) và dùng mặc định; không nơi gọi nào truyền giá trị chưa kiểm.
  - `[low]` `reject` EC: weekStartDay ngoài 1–7 trong bản release — trùng BH-10.
  - `[low]` `reject` EC: Period dựng tay với start/end giờ địa phương — Period chỉ được tạo trong currentPeriod với UTC.
  - `[low]` `reject` EC: năm của CalendarDay ngoài 0..9999 — trùng BH-11.
  - `[low]` `patch` EC: test no-double bỏ sót `int / int`, `num`, số thập phân viết thẳng — trùng BH-12; đã sửa.
  - `[low]` `reject` EC: nháy lồng / dấu `\` ngay trước xuống dòng trong stripComments — trùng BH-13.
  - `[false]` `reject` EC (claim): "cộng dồn khi hai phía trùng khoá" mà code chỉ cộng khi cùng tiền tệ — một Money không chứa được hai tiền tệ; doc của hàm ghi rõ "add up when their currencies match".
  - `[low]` `patch` VG: test localDateOf không bắt được việc bỏ `toLocal()` trên máy UTC — đã thêm khẳng định khứ hồi giờ địa phương → `.toUtc()` → localDateOf.
  - `[low]` `patch` VG: không test giới hạn trên của toAmount — đã thêm ca vượt maxMinorAmount (bị từ chối) và ca đúng bằng (được nhận).
  - `[low]` `patch` VG: accountBalance không được test với mục góp khác tiền tệ — đã thêm khẳng định accountBalance trong test 'a contribution in another currency is left out'.
  - `[low]` `defer` VG: nhánh giữ tiền tệ tài khoản khi hai phía cùng khoá chỉ test một thứ tự — đã ghi vào deferred (3.4/Epic 7).
  - `[low]` `defer` VG (other): tài khoản liên kết không có trong snapshot — gộp với mục _balanceKey.
  - `[false]` `reject` IA: no-double chỉ là test văn bản, không phải lint — AC cho phép "lint/test"; test chạy trong `flutter test` của CI.
  - `[low]` `reject` IA: tính độc quyền của hàm quy đổi chỉ nằm ở doc — chỉ có đúng một hàm công khai; muốn ép buộc thì phải có công cụ phân tích riêng.
  - `[false]` `reject` IA: không có hàm gom danh sách theo ngày/tuần/Kỳ — mọi hàm Kỳ/tuần chỉ nhận CalendarDay (occurred_on); gom danh sách là việc của Sổ ở Story 3.10.
  - `[false]` `reject` IA: tổng đa tiền tệ "đúng tới đồng" chưa có — đa tiền tệ thuộc Epic 7 theo epics.
  - `[false]` `reject` IA: tài khoản đã xoá xét theo cả Giao dịch, không theo từng phía — Chuyển khoản vẫn `shown` và vẫn góp cho phía còn dùng; màn chi tiết lọc theo phía; tài khoản đã xoá không hiện.
  - `[false]` `reject` IA: chính sách thẻ ghi nợ và Quỹ riêng trên Thu/Chi vượt AC — đúng spine AD-3 ("Thu/Chi ở sổ chung không bao giờ mang pf:") và FR-7; đã ghi là [ASSUMPTION] trong spec.
  - `[false]` `reject` IA: newId/companionId không được dùng — story không có use case tạo Giao dịch; AC chỉ yêu cầu không định nghĩa lại.

## Design Notes

**Quy tắc `ledgerVisibility`** (thứ tự): `deletedAt != null` → `deleted`; phí (`feeOf` có và Giao dịch gốc có trong snapshot với `deletedAt`) → `deleted`; Thu/Chi mà Tài khoản tiền (`Owned`) có trong snapshot và đã xoá → `accountDeleted`; Chuyển khoản mà **cả hai** phía là `Owned` của Tài khoản tiền đã xoá → `accountDeleted`; còn lại `shown`. Tài khoản tiền không có trong snapshot coi như còn dùng (không lặng lẽ giấu dữ liệu). `PrivateFundOf` luôn coi là còn dùng. Ẩn (`hidden`) và `includeInTotal` không ảnh hưởng.

**Quy tắc `balanceContribution`** (chỉ khi `shown`): Thu → `+amount`; Chi → `−amount` (số âm trừ thẳng); Chuyển khoản → nguồn `−amount`, đích `+(toAmount ?? amount)`. Phí là một Chi riêng của nguồn nên tự cộng vào. Khoá `Owned(id)` của thẻ ghi nợ có `linkedAccountId` được đổi sang `Owned(linkedAccountId)` cho mọi loại Giao dịch `[ASSUMPTION: PRD chỉ nói Chi; áp đều để thẻ không có số dư riêng]`. Phía Chuyển khoản tới Tài khoản tiền đã xoá vẫn có mục góp (vô hại vì không hiện; đúng ngay khi khôi phục).

**Ví dụ freezed union** (mẫu, không bắt buộc từng chữ):
```dart
@freezed
sealed class AccountRef with _$AccountRef {
  const factory AccountRef.owned(String accountId) = Owned;
  const factory AccountRef.privateFundOf(String membershipId) = PrivateFundOf;
}
```
Nếu freezed 4.0.3 không sinh được mã trên toolchain này, dừng và ghi lại lỗi thay vì viết tay bản thay thế âm thầm.

**Half-even:** với tử số `n` và mẫu số dương `d`: `q = n ~/ d` (về 0), phần dư `r`; so `2|r|` với `d`: lớn hơn → tăng |q|; bằng → tăng |q| khi `q` lẻ.

## Verification

**Commands:**
- `dart run build_runner build` -- expected: sinh `*.freezed.dart`, không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') $(git ls-files --others --exclude-standard '*.dart')` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm test mới và golden cũ).

## Auto Run Result

Status: done

**Tóm tắt:** thêm lõi domain thuần Dart cho Epic 3: hàm quy đổi tỷ giá duy nhất (`convertMoney`, half-even tự viết trên BigInt), kiểu `CalendarDay` cho `occurred_on` cùng `periodOf`/`weekStartOf`/`Period.contains`, entity freezed sealed `Transaction` (Thu/Chi/Chuyển khoản), `AccountRef`, `Account` + `AccountVisibility`, cặp hàm `ledgerVisibility`/`balanceContribution`, hàm số dư `accountBalances`/`accountBalance`, và test cấm `double` trong `lib/domain/`. Đây là lần đầu repo dùng freezed (4.0.3 chạy được với cú pháp constructor mới của Dart 3.14).

**File thay đổi:**
- `lib/domain/money/fx.dart` — `isValidRate`, `convertMoney` (AD-10).
- `lib/domain/period/calendar_day.dart` — `CalendarDay` (`tryParse`, `localDateOf`, `iso`, `weekday`, `addDays`, `utcMidnight`).
- `lib/domain/period/period.dart` — thêm `defaultWeekStartDay`, `periodOf`, `Period.contains`, `weekStartOf`.
- `lib/domain/transactions/account_ref.dart` — `AccountRef.owned` / `.privateFundOf`.
- `lib/domain/transactions/transaction.dart` — `TransactionKind`, `TransactionOrigin`, `Transaction` sealed, `compareByOccurrence`, `validateTransaction`.
- `lib/domain/accounts/account.dart` — `AccountType`, `AccountVisibility`, `Account` (không có trường số dư).
- `lib/domain/ledger/ledger_rules.dart` — `LedgerSnapshot`, `LedgerVisibility`, `ledgerVisibility`, `balanceContribution`.
- `lib/domain/reports/balances.dart` — `accountBalances`, `accountBalance`.
- `lib/domain/consent/consent.dart`, `lib/domain/settings/user_settings.dart` — chỉ thêm comment `no-double-check:` trên hai dòng `is! num` có sẵn (đọc số lưu trữ, không phải tiền).
- Xoá `lib/domain/ledger/.gitkeep`, `lib/domain/reports/.gitkeep`.
- Test: `test/domain/money/fx_test.dart`, `test/domain/period/calendar_day_test.dart`, `test/domain/period/period_test.dart`, `test/domain/transactions/transaction_test.dart`, `test/domain/ledger/ledger_rules_test.dart`, `test/domain/reports/balances_test.dart`, `test/domain/no_double_test.dart`, fixture `test/support/ledger_fixtures.dart`.
- `_bmad-output/implementation-artifacts/epic-3-context.md` — ngữ cảnh Epic 3 biên soạn lần đầu.

**Review:** 50 phát hiện từ 4 lớp (Blind Hunter, Edge Case Hunter, Verification Gap, Intent Alignment). Patch: 5 nhóm (8 dòng log), đều mức low — kiểm khoảng amount không dùng `abs()` (tràn −2^63), test no-double mạnh hơn (`num`, phép chia `/`, số thập phân viết thẳng, bỏ qua nội dung chuỗi, có dấu miễn trừ `no-double-check:` một dòng), test khứ hồi `localDateOf`, test giới hạn `toAmount`, test `accountBalance` khác tiền tệ. Hoãn: 3 mục (frontmatter `deferred`) về thẻ ghi nợ — kiểm tra liên kết thẻ, cách xử lý khi xoá thẻ hoặc tài khoản liên kết (medium, cần chốt ở Story 3.4/3.16 theo Money Manager), test thứ tự ngược khi hai phía cùng khoá. Bác: mọi mục còn lại, lý do ghi từng dòng trong Review Triage Log.

**Đề xuất review tiếp:** `false` — các patch đều mức low (0 high, 0 medium được patch).

**Kiểm chứng:** `dart run build_runner build` (23 output), `dart format --set-exit-if-changed` (exit 0, chạy qua `xargs -n 100` vì giới hạn dòng lệnh Windows), `flutter analyze` (No issues found), `dart run tool/check_imports.dart` (OK), `flutter test` (1685 pass, 1 skip có sẵn). Mọi dòng I/O Matrix có test và đã chạy. Story chỉ có domain, không UI, nên không có automation test (`integration_test`).

**Rủi ro còn lại:**
- Quy tắc thẻ ghi nợ (chuyển mọi mục góp sang tài khoản liên kết) là `[ASSUMPTION]` chưa kiểm trên Money Manager; xoá thẻ ghi nợ hiện làm Số dư tài khoản liên kết đổi — Story 3.4/3.16 phải chốt.
- `toString()` do freezed sinh cho `Transaction`/`Account` có số tiền, ghi chú, tên: không được log thẳng entity (quy tắc riêng tư log); các story sau cần lưu ý.
- `validateTransaction` chỉ kiểm hình dạng tự thân; kiểm theo tài khoản (tiền tệ, tài khoản ẩn/đã xoá) thuộc use case ghi ở Story 3.8/3.9.
