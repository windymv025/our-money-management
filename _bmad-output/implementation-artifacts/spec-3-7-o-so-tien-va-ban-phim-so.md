---
title: 'Story 3.7: Ô số tiền và bàn phím số'
type: 'feature'
created: '2026-12-01'
baseline_revision: 'c45104afd8c6dee03c488ef8e42b605c72ce2531'
status: 'done'
review_loop_iteration: 0
followup_review_recommended: false
context:
  - '{project-root}/_bmad-output/implementation-artifacts/epic-3-context.md'
warnings: ['oversized']
deferred: []
---

<intent-contract>

## Intent

**Problem:** Story 3.8/3.9/3.13/3.14 cần ô số tiền có bàn phím số riêng (`+ − × ÷`, `000`, xoá, số âm, kết quả "= 392.000 ₫") nhưng app chưa có bộ tính biểu thức, widget `amount-input`/`keypad-key`, bố cục form có bàn phím, cũng chưa có cách hiển thị số tiền có dấu `+`/`−` theo loại và nhãn đọc dựng từ giá trị ("Chi 392.000 đồng"); các chỗ hiện số tiền hôm nay tự lặp `Text(formatMoney(...))` và trình đọc màn hình đọc ký tự `−`/`₫`.

**Approach:** Hàm thuần Dart trong `lib/domain/money/` sửa và tính biểu thức (số nguyên/BigInt, không `double`); ở presentation: `MoneyText` + hàm nhãn đọc dùng chung, `AmountInputController`, `AmountInput`, `AmountKeypad` và `AmountFormLayout` (vùng cuộn + thanh Lưu + bàn phím, dọc/ngang/chữ lớn). Chưa có màn nào dùng ô số tiền (S11 là 3.8); các chỗ hiện số tiền hiện có chuyển sang `MoneyText`.

## Boundaries & Constraints

**Always:**
- **Biểu thức (domain, `lib/domain/money/amount_expression.dart`)** — chuỗi chuẩn chỉ gồm `0-9`, `.` (dấu thập phân chuẩn, độc lập Ngôn ngữ), `+`, `−` (U+2212), `×`, `÷`; không bao giờ chứa dấu phân cách hàng nghìn. `enum AmountKey { digit0…digit9, tripleZero, decimal, plus, minus, times, divide, backspace }`.
  - `String pressAmountKey(String expression, AmountKey key, {required int minorDigits})` — số đang gõ = phần sau phép tính cuối. Chữ số: số đang gõ là `"0"` → thay bằng chữ số đó, ngược lại nối. `000`: số đang gõ rỗng hoặc `"0"` → số đó thành `"0"`, ngược lại nối `000`. `decimal`: `minorDigits == 0` hoặc số đã có `.` → không đổi; số rỗng → nối `0.`; ngược lại nối `.`. Phép tính: biểu thức rỗng → chính phép tính đó (kể cả `+ × ÷`, để hiện lỗi); ký tự cuối là phép tính → thay nó (theo MM; vì vậy `5×−3` không gõ được); ngược lại nối. `backspace` bỏ ký tự cuối.
  - `Result<AmountValue, AmountExpressionError> evaluateAmountExpression(String expression, String currency, {bool allowZero = false})` — nhân chia trước, cộng trừ sau, trái sang phải; `−` ở đầu là số âm. Tính bằng phân số BigInt theo đơn vị nhỏ nhất, chỉ làm tròn **kết quả cuối** về đơn vị nhỏ nhất bằng **half-even** (cùng quy tắc AD-10); `AmountValue(Money money, {bool rounded})` với `rounded` khi phải làm tròn. Lỗi (sealed `AmountExpressionError`), kiểm theo thứ tự: rỗng → `empty`; bắt đầu bằng `+ × ÷` → `startsWithOperator(op)`; kết thúc bằng phép tính (kể cả chỉ có `−`) → `incomplete(op)`; một số có nhiều chữ số lẻ hơn tiền tệ → `tooManyFractionDigits`; chia cho số bằng 0 → `divideByZero`; |kết quả| > `maxMinorAmount` → `tooLarge`; kết quả 0 khi `!allowZero` → `zero`; chuỗi không hợp lệ khác → `invalid`.
  - `String amountExpressionOf(Money money)` — điền sẵn cho luồng sửa sau này: `0` → `""`, âm → `−` ở đầu, tiền tệ có phần lẻ luôn đủ chữ số (`150050` USD → `1500.50`).
- **Số và dấu dùng chung:** thêm `formatMoneyNumber(Money, AppLanguage, {bool trimZeroFraction = false})` vào `money_format.dart` (giá trị tuyệt đối, nhóm theo Ngôn ngữ, không ký hiệu); `formatMoney` dựng trên nó, **hành vi không đổi** (test hiện có giữ nguyên).
- **`MoneyText` (`lib/presentation/common/money_text.dart`)** — `enum AmountTone { income, expense, transfer, neutral }`; `formatSignedMoney(money, tone, language)`: income > 0 → `+`; income < 0 → `−`; expense > 0 → `−`; expense < 0 (hoàn tiền) → `+`; transfer/neutral → không dấu riêng (số âm vẫn có `−` từ `formatMoney`); 0 → không dấu. Màu theo dấu hiển thị: `+` → `incomeText`, `−` → `expenseText`, không dấu → transfer: `transfer`, neutral: `style.color ?? onSurface`. Luôn tabular figures. Semantics: `excludeSemantics` chữ hiển thị, nhãn = `amountSpokenLabel(...)` (hoặc `semanticsLabel` truyền vào), gắn `LocaleStringAttribute` theo Ngôn ngữ (UX-DR303).
- **Nhãn đọc (`lib/presentation/common/money_speech.dart`, qua ARB):** `spokenMoney(l10n, language, money)` = số (`formatMoneyNumber(..., trimZeroFraction: true)`) + tên tiền tệ ("đồng"/"dong", "đô la Mỹ"/"US dollars", "euro"/"euros", mã khác giữ nguyên), số âm thêm "âm"/"minus" ở đầu. `amountSpokenLabel(l10n, language, money, tone)`: income ≥ 0 "Thu X", < 0 "Giảm thu X"; expense ≥ 0 "Chi X", < 0 "Hoàn tiền X"; transfer "Chuyển khoản X"; neutral = `spokenMoney` (X là giá trị tuyệt đối trừ neutral). Ví dụ: `Money(392000,'VND')`, expense, vi → "Chi 392.000 đồng"; en → "Expense 392,000 dong".
- **`AmountInputController` (`lib/presentation/amount/amount_input_controller.dart`, `ChangeNotifier`)**: `currency` (đổi được, giữ biểu thức), `allowZero`, `initial: Money?` (qua `amountExpressionOf`); `expression`, `evaluation`, `press(AmountKey)`, `clear()`, `replaceText(String, AppLanguage)` (xoá rồi gõ lại từng ký tự qua `amountKeyForCharacter`). `amountKeyForCharacter(char, language)`: `0-9`; `+`; `-`/`−` → minus; `*`/`x`/`X`/`×` → times; `/`/`÷` → divide; dấu thập phân của Ngôn ngữ (vi `,`, en `.`) → decimal; dấu còn lại và ký tự khác → `null` (bỏ qua — FR-45: với VND cả `.` và `,` chỉ là phân cách nên không đổi giá trị).
- **`AmountInput` (`lib/presentation/amount/amount_input.dart`)** theo DESIGN `amount-input`: khối nền `surfaceContainerLow`, viền `outline` 1px (tiêu điểm `primary` 2px, lỗi `error` 2px), bo `AppRadius.lg`, đệm `spaceMd`; nhãn hiện cố định "Số tiền" (`label-md`); dòng biểu thức: ký hiệu tiền (`headline-lg`, `onSurfaceVariant`; vi đứng sau, en đứng trước như `formatMoney`) + biểu thức hiển thị (`display-lg-mobile`, tabular, `.` hiện thành dấu thập phân của Ngôn ngữ, xuống dòng khi dài) + con trỏ tĩnh 2px `primary` khi có tiêu điểm; rỗng → "0" màu `onSurfaceVariant`. Dòng kết quả (`headline-md`, tabular, không bao giờ cắt): `= ` + `formatMoney`, màu theo `tone` (income/expense/transfer/neutral) nhưng kết quả âm luôn `expenseText`; `rounded` → thêm " (đã làm tròn)". Lỗi (trừ `empty`) → `FieldError` thay dòng kết quả; rỗng → không có dòng kết quả. Chạm → lấy tiêu điểm + `onTap`; **không mở bàn phím hệ thống**. Bàn phím vật lý khi có tiêu điểm: ký tự qua `amountKeyForCharacter`, Backspace xoá, Enter → `onSubmitted`. Semantics: `textField`, nhãn "Số tiền" + ", " + từ loại (Chi/Thu/Chuyển khoản; neutral không có), giá trị = biểu thức đọc (số như đã gõ, phép tính bằng chữ "cộng/trừ/nhân/chia", `−` đầu = "âm") + ", bằng " + `spokenMoney` (+ ", đã làm tròn") hoặc + ", " + thông báo lỗi; `onSetText` → `replaceText`; custom action "Xoá hết". Lỗi được thông báo lịch sự (`SemanticsService.sendAnnouncement`) **1 giây sau lần đổi cuối**, không đọc từng phím. Lỗi hiện bằng `amountExpressionErrorMessage(l10n, error, currency)` (tên khác `amountErrorMessage` của form tài khoản; trả cả `empty` = "Nhập số tiền" cho lý do của nút Lưu ở 3.8).
- **`AmountKeypad` (`lib/presentation/amount/amount_keypad.dart`)**: lưới 4 cột `7 8 9 ÷ / 4 5 6 × / 1 2 3 − / 000 0 ⌫ +`, khoảng cách `spaceSm`, nền khung `surface`, đệm 8/16/4. Tiền tệ có phần lẻ: phím `000` thành phím dấu thập phân (`,` vi / `.` en). `keypad-key`: nền `surfaceContainer`, nhấn `surfaceContainerHigh`, chữ `onSurface` `headline-sm`, bo `AppRadius.md`, cao tối thiểu 48 (`AppSpacing.minTouchTarget`) và giãn theo chữ, các phím một hàng cao bằng nhau. `keypad-key-operator` (÷ × − +): nền `surfaceContainerHigh`, nhấn `surfaceContainerHighest`, chữ `primary` `headline-md`. Chữ trên phím co tối đa 1.5× (`keypadGlyphMaxScale`, khuôn `bottomNavLabelMaxScale`), nhãn đọc không đổi. `PressScale` + `FocusRing`; chạm phím không lấy tiêu điểm khỏi ô số tiền. Nhãn đọc: digit = chữ số; "cộng", "trừ", "nhân", "chia", "ba số không", "xoá", dấu thập phân "dấu phẩy" (en: "plus", "minus", "times", "divide", "triple zero", "delete", "point"); nhóm "Bàn phím số"/"Numeric keypad". Nhấn giữ ⌫ → xoá hết (gợi ý nhấn giữ "xoá hết").
- **`AmountFormLayout` (`lib/presentation/amount/amount_form_layout.dart`)** — `fields`, `saveButton`, `keypad` (null = ẩn). Thanh Lưu: khuôn thanh dính đáy của `account_form_screen.dart` (nền `surface`, viền trên `outlineVariant`, đệm ngang `margin` dọc `spaceSm`, rộng tối đa `mediumMaxContentWidth`). Trường trong `SingleChildScrollView`, rộng tối đa `mediumMaxContentWidth`. Ngang (`width > height`) có bàn phím → hàng [trường (cuộn) | bàn phím bên phải, rộng `min(45% bề ngang, 420)`, cuộn được] trên thanh Lưu rộng hết. Dọc, cỡ chữ < `amountLargeTextScale` (1.75, cùng mốc 175% của UX-DR297) → trường (cuộn) / thanh Lưu / bàn phím ở đáy. Dọc, cỡ chữ ≥ 1.75 → [trường + bàn phím] cùng cuộn, thanh Lưu ở đáy. `SafeArea` dưới cho phần nằm đáy.
- **Chỗ hiện số tiền hiện có dùng `MoneyText`, hình giữ nguyên:** `account_card.dart` (số dư), `account_group_header.dart`, `account_sections.dart` (`AccountTotalLine`) — tone neutral; `boundedAmount` nhận `Widget`. `period_card.dart`: "Còn lại" neutral (style màu `primary`, âm → `expenseText`); ô Thu tone income, ô Chi tone expense (thêm `+`/`−`, tabular — đổi hình chủ ý theo bảng "Tổng Thu / Chi") với `semanticsLabel: spokenMoney(...)` vì nhãn ô đã nói "Thu"/"Chi".
- Chuỗi chỉ qua ARB `vi`/`en` (mọi key có `@key.description`); mỗi key có placeholder thêm override ở `test/support/long_text_localizations.dart`. `domain/` thuần Dart, qua `no_double_test` (không `/`, `double`, `num`).

**Never:**
- Không làm S11/form ghi, nút "Lưu · X" và nhãn "Lưu" từ 175%, nút "Ẩn bàn phím số", ẩn/hiện bàn phím theo trường đang có tiêu điểm, panel expanded không bàn phím, ô phí (3.8/3.9); không ghi gì vào sổ, không đổi `LedgerWriter`/Rules/Functions.
- Không chip +10k/+50k, không hiểu số theo nghìn; không dán (paste) ngoài `onSetText`; không lưu biểu thức (chỉ số đã tính); không `TextField`/`EditableText` cho ô số tiền; không `double` trong `domain/`; không đổi hành vi `formatMoney`/`parseMoneyInput`.
- Không chạy test trên `dev`/`prod`, không deploy, không sửa `.github/`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Cộng (UJ-2) | VND, tone expense, phím `3 5 0` `000` `+` `4 2` `000` | biểu thức `350000+42000`; dòng "= 392.000 ₫" màu `expenseText`; semantics "Số tiền, Chi" / "350000 cộng 42000, bằng 392.000 đồng" | — |
| Thứ tự phép tính | `1000+2000×3`, `9000÷3−1000` | 7.000 ₫; 2.000 ₫ | — |
| Số âm | `−25000`, tone income | "= −25.000 ₫" màu `expenseText`, `AmountValue(Money(-25000))` | — |
| Thay phép tính | `5000+` rồi `×` | `5000×` | `incomplete(×)` → "Chưa xong — bỏ dấu × ở cuối hoặc gõ tiếp" |
| Bắt đầu bằng phép tính | rỗng rồi `×`, rồi `5` | `×5` | "Không thể bắt đầu bằng ×" |
| `000` và số 0 | rỗng `000`; `0` rồi `5`; `5` `000` | `0`; `5`; `5000` | — |
| Chia cho 0 | `500000÷0` | — | "Không chia được cho 0" |
| Làm tròn VND | `100000÷3`; `5÷2`; `7÷2` | "= 33.333 ₫ (đã làm tròn)"; 2 ₫; 4 ₫ (half-even) — vẫn là giá trị hợp lệ | — |
| Kết quả 0 | `5000−5000` | `allowZero: false` → lỗi; `allowZero: true` → `Money(0)` | "Số tiền phải khác 0" |
| Quá lớn | kết quả > 9.007.199.254.740.991 đơn vị nhỏ | — | "Số tiền quá lớn" |
| USD thập phân | USD, vi: phím `1 5` `,` `5` `×` `2` | hiện `15,5×2`, "= 31,00 US$"; en hiện `15.5×2`, "= US$31.00"; phím `000` là dấu thập phân | — |
| Quá chữ số lẻ | USD gõ `1.505` (bàn phím vật lý, en) | — | "US$ chỉ có 2 chữ số sau dấu phẩy" / "US$ allows 2 decimal places" |
| Dấu phân cách VND | bàn phím vật lý `20.000` hoặc `20,000` | biểu thức `20000`, 20.000 ₫ | — |
| Bàn phím vật lý | `350000*2`, `100/4`, `x`, Backspace, Enter | `350000×2`, `100÷4`, `×`, xoá ký tự cuối, gọi `onSubmitted` | — |
| Trình đọc màn hình | `onSetText("12 000 + 3")`; action "Xoá hết"; nhấn giữ ⌫ | biểu thức `12000+3`; rỗng; rỗng | — |
| Rỗng | chưa gõ | không dòng kết quả, không lỗi hiện; `amountExpressionErrorMessage(empty)` = "Nhập số tiền" | — |
| Chữ lớn / ngang | 360×800 @200%; 800×360 và 640×360 @200% | dọc: trường + bàn phím cùng cuộn, thanh Lưu ở đáy; ngang: bàn phím bên phải; không tràn, chữ phím không bị cắt, phím ≥ 48 cao | — |
| Hiển thị có dấu | expense 392000 / income 5000000 / expense −25000 / income −X / transfer / neutral −200000 | `−392.000 ₫` đỏ "Chi 392.000 đồng"; `+5.000.000 ₫` xanh "Thu 5.000.000 đồng"; `+25.000 ₫` xanh "Hoàn tiền 25.000 đồng"; `−X ₫` đỏ "Giảm thu X đồng"; không dấu `transfer` "Chuyển khoản …"; `−200.000 ₫` đỏ "âm 200.000 đồng" | — |

</intent-contract>

## Code Map

- `lib/domain/money/money.dart` -- `Money`, `minorDigitsOf` (VND 0, còn lại 2).
- `lib/domain/money/money_format.dart` -- `maxMinorAmount` (:8), `minusSign` (:11), `currencySymbolOf` (:18), `_numberLocale`/`_powerOfTen`, `formatMoney` (:50, tách phần số ra `formatMoneyNumber`), `parseMoneyInput` (không đổi). Test: `test/domain/money/money_format_test.dart`.
- `lib/domain/money/fx.dart` -- `convertMoney` có half-even tự viết: khuôn làm tròn BigInt.
- `lib/domain/core/result.dart` -- `Result`, `Ok`, `Err`.
- `test/domain/no_double_test.dart` -- quét `lib/domain/`: cấm `double`, `num`, `toDouble(`, toán tử `/` (cho phép `~/`), số thập phân; dùng `~/` và BigInt.
- `lib/presentation/theme/app_theme.dart:39` -- `context.appColors`, `context.appElevation`; `focusRingLayer`. `app_colors.dart` -- `incomeText`, `expenseText`, `transfer`, `primary`, `onSurface(Variant)`, `surface`, `surfaceContainerLow/…/Highest`, `outline(Variant)`, `error`.
- `lib/presentation/theme/app_typography.dart` -- `textStyleFromToken(token, tabularFigures:)` (:14), `AppTypography.labelMd`, `displayLgMobile`, `headlineLg/Md/Sm`, `currencyBody`, `currencyDisplay`, `byToken`. `design_tokens.dart` -- `AppSpacing` (`spaceSm`, `spaceMd`, `margin`, `minTouchTarget` = 48), `AppRadius.md` (12, phím), `AppRadius.lg` (16, ô số tiền); chỉ file này có literal màu (`color_literal_scan_test.dart`).
- `lib/presentation/theme/focus_ring.dart` -- `FocusRing(borderRadius:, child:)`; `motion.dart` -- `PressScale`, `reduceMotionOf`.
- `lib/presentation/shell/app_bottom_nav.dart:27,262` -- `bottomNavLabelMaxScale` + `MediaQuery.textScalerOf(context).clamp(maxScaleFactor:)`: khuôn cho `keypadGlyphMaxScale = 1.5`.
- `lib/presentation/shell/window_class.dart` -- `mediumMaxContentWidth` (680), `windowClassOf(context).margin`.
- `lib/presentation/accounts/account_form_screen.dart:597-655` -- thanh Lưu dính đáy (khuôn chrome cho `AmountFormLayout`); `amountErrorMessage` (:46-52) giữ nguyên cho form tài khoản; ô số dư ban đầu vẫn là `TextFormField` (không đổi).
- `lib/presentation/common/field_error.dart` -- `FieldError` (biểu tượng + chữ) cho lỗi biểu thức.
- `lib/presentation/sync/connectivity_announcer.dart:55-65` -- khuôn `SemanticsService.sendAnnouncement(View.of(context), message, Directionality.of(context))`.
- `lib/presentation/accounts/account_card.dart:21-28` (`boundedAmount(double, Text)` → `Widget`), `:126-137` (số dư); `account_group_header.dart:76-88`; `account_sections.dart:75-130` (`AccountTotalLine`); `lib/presentation/home/period_card.dart:127-131` ("Còn lại"), `:144-155` + `_PeriodTile` (:171-239, `figure` là `String` → nhận widget/`Money` + tone).
- `lib/l10n/app_vi.arb` (template, có `description`), `app_en.arb` (chỉ giá trị; `test/l10n/arb_keys_test.dart` đòi cùng bộ key). Có sẵn `homePeriodIncome`/`homePeriodExpense`, `categoryKindIncome/Expense`. Key mới gợi ý: `amountInputLabel`, `amountToneIncome/Expense/Transfer`, `amountSpokenIncome/Expense/Refund/IncomeReversal/Transfer/Negative`, `moneySpokenVnd/Usd/Eur/Other`, `amountResultRounded`, `amountResultSpoken`, `amountRoundedSpoken`, `amountError{Empty,Incomplete,StartsWith,DivideByZero,Zero,TooLarge,TooManyDecimals,Invalid}`, `amountClearAll`, `keypadLabel`, `keypad{Plus,Minus,Times,Divide,TripleZero,Delete,Decimal}`, `keypadDeleteLongPressHint`. Tên "…Label" cho nhãn đọc theo quy ước hiện có.
- `test/support/long_text_localizations.dart:217-226` -- key có placeholder phải override, không thì ném `UnsupportedError`.
- `test/support/theme_harness.dart` -- `setUpTestView(tester, {size, textScale, brightness, …})`, `themedApp(home:)`: harness cho widget/golden thành phần. `test/flutter_test_config.dart` -- font, `goldenDiffTolerance`.
- Golden: `test/presentation/<feature>/goldens/{linux,windows}/*.png`, mỗi file test có `const Set<String> goldenPlatforms = {'linux', 'windows'}` và `skip:`; ví dụ `test/presentation/accounts/account_form_screen_test.dart:28,739-750`, `test/presentation/theme/theme_golden_test.dart:13-20`. Linux golden tạo trong WSL `Ubuntu` (có, đang dừng) bằng Flutter 3.50.1.
- `test/support/design_md.dart` -- `readDesignFrontmatter()`; khuôn `test/presentation/shell/shell_design_md_test.dart:18` để so token `amount-input`/`keypad-key`/`keypad-key-operator` với DESIGN.md.
- Test bị ảnh hưởng khi chuyển sang `MoneyText`/thêm dấu ở period card: `test/presentation/home/home_body_test.dart`, `test/presentation/shell/app_shell_test.dart`, `test/presentation/accounts/*_test.dart`, `test/app/app_locale_test.dart`, golden shell/accounts nếu có period card/số tiền.

## Tasks & Acceptance

**Execution:**
- `lib/domain/money/money_format.dart` -- thêm `formatMoneyNumber`, `formatMoney` dựng trên nó -- dùng chung cho nhãn đọc, không đổi hành vi.
- `lib/domain/money/amount_expression.dart` (mới) -- `AmountKey`, `pressAmountKey`, `evaluateAmountExpression`, `AmountValue`, `AmountExpressionError`, `amountExpressionOf` -- lõi thuần, test được.
- `lib/presentation/common/money_speech.dart`, `money_text.dart` (mới) -- `spokenMoney`, `amountSpokenLabel`, `AmountTone`, `formatSignedMoney`, `MoneyText`.
- `lib/presentation/amount/amount_input_controller.dart`, `amount_input.dart`, `amount_keypad.dart`, `amount_form_layout.dart` (mới) -- controller, ô, bàn phím, bố cục; `amountExpressionErrorMessage(l10n, AmountExpressionError, currency)` đặt cạnh `AmountInput`.
- `lib/presentation/accounts/{account_card,account_group_header,account_sections}.dart`, `lib/presentation/home/period_card.dart` -- dùng `MoneyText`.
- `lib/l10n/app_vi.arb`, `app_en.arb`, `test/support/long_text_localizations.dart` -- chuỗi mới + override.
- `test/domain/money/amount_expression_test.dart` (mới), `money_format_test.dart` -- mọi dòng biểu thức/lỗi/làm tròn của ma trận (cả half-even âm, USD, `000`, thay phép tính, `amountExpressionOf` khứ hồi qua `evaluateAmountExpression`), `formatMoneyNumber`.
- `test/presentation/common/money_text_test.dart` (mới) -- bảng dấu/màu/nhãn đọc vi+en, `LocaleStringAttribute`.
- `test/presentation/amount/amount_input_test.dart`, `amount_keypad_test.dart`, `amount_form_layout_test.dart`, `amount_design_md_test.dart` (mới) -- gõ qua phím, bàn phím vật lý, `onSetText`, "Xoá hết", nhấn giữ ⌫, semantics ô và từng phím (vi/en), thông báo lỗi sau 1 giây (không trước), USD đổi phím thập phân, phím ≥ 48 và chữ không bị cắt ở 200%, ba bố cục (dọc 100%, dọc 200%, ngang 800×360/640×360 @200%) không tràn ở cả hai ngôn ngữ và 320×640; golden (light) `amount_input_states.png` (rỗng, `350000+42000` có tiêu điểm, `−25000`, lỗi `350000+`, `100000÷3`), `amount_keypad_vnd.png`, `amount_keypad_usd.png`, `amount_form_layout_portrait.png`, `amount_form_layout_200.png`, `amount_form_layout_landscape.png` cho Windows và Linux (WSL).
- Test hiện có của các màn đã chuyển sang `MoneyText` -- cập nhật kỳ vọng chữ (dấu `+`/`−` ở period card) và golden bị đổi (Windows + Linux).

**Acceptance Criteria:**
- Given `AmountInput` + `AmountKeypad` dùng chung một `AmountInputController` (VND, tone expense), when chạm `3 5 0 000 + 4 2 000`, then ô hiện `350000+42000` và dòng "= 392.000 ₫" màu `expenseText`, `controller.evaluation` là `Ok(AmountValue(Money(392000,'VND')))`.
- Given ô số tiền tab Thu hoặc Chi, when gõ `−` ở đầu rồi `25000`, then dòng kết quả "= −25.000 ₫" và `evaluation` là `Money(-25000)` (không bị chặn).
- Given trình đọc màn hình, when đọc ô, từng phím và `MoneyText`, then nhãn dựng từ giá trị theo bảng vi/en (ô "Số tiền, Chi" + "350000 cộng 42000, bằng 392.000 đồng"; phím "cộng", "trừ", "nhân", "chia", "ba số không", "xoá"; "Chi 392.000 đồng"), và các chỗ hiện số tiền cũ (thẻ Tài khoản tiền, tổng, period card) đọc theo cùng hàm.
- Given cỡ chữ 200% hoặc máy xoay ngang, when `AmountFormLayout` có bàn phím, then vùng trên thanh Lưu cuộn được, phím giãn chiều cao (≥ 48), không chữ số nào bị cắt, ở ngang bàn phím nằm bên phải; có widget test và golden cho `amount-input` và bàn phím.
- Given `flutter test`, `flutter analyze`, `dart format`, `check_imports`, when chạy, then đều đạt; integration test Android hiện có vẫn đạt.

## Spec Change Log

## Review Triage Log

### 2026-12-01 — Review pass
- verdicts: 30 findings — high 0, medium 2, low 23, false 5, maybe-false 0
- findings:
  - `[low]` `[reject]` (blind) `onSetText` nhận chuỗi dựng từ giá trị đọc ("350000 cộng 42000, bằng 392.000 đồng") nên công cụ tự ghép chuỗi (Voice Access) sẽ ra số dính — chỉ xảy ra khi công nghệ hỗ trợ ghép văn bản từ giá trị hiện có (TalkBack dán dùng ACTION_PASTE, không vào đây); spec đòi giá trị đọc bằng chữ; sửa cần thêm nhánh tách tiền tố hoặc tách node.
  - `[low]` `[patch]` (blind) Phím thập phân của bàn phím số (numpad) gửi `.` nên ở tiếng Việt không gõ được phần lẻ USD/EUR — vá: `numpadDecimal` luôn là `AmountKey.decimal` (VND không đổi gì), có test vi/USD và VND. (Phần "`15.50` ở vi thành 1550" là đúng FR-45: ở vi `.` là phân cách hàng nghìn.)
  - `[low]` `[reject]` (blind) Ô Thu/Chi ở period card hiện `+` cho tổng Chi âm nhưng đọc "âm …" — tổng Chi âm chưa tới được (Home luôn truyền 0 tới Epic 4); đọc theo giá trị vẫn đúng nghĩa ("Chi, âm 25.000 đồng").
  - `[low]` `[patch]` (blind) Lỗi quá chữ số lẻ khi tiền tệ không có phần lẻ đọc "₫ chỉ có 0 chữ số…", tiếng Anh "1 decimal places" — vá: `amountErrorTooManyDecimals` thành ICU plural (`=0` "₫ không có phần thập phân" / "has no decimal places", `=1` tiếng Anh số ít), có test ca VND.
  - `[low]` `[reject]` (blind) Tiếng Anh đọc "1 US dollars" — chỉ khi số tiền đúng 1 đơn vị ngoại tệ; số đã định dạng sẵn nên sửa cần thêm tham số đếm.
  - `[low]` `[reject]` (blind) Thông báo lỗi chạy cả khi form đổi `currency`/`allowZero` và lặp lại cùng lỗi sau mỗi lần sửa — vẫn chỉ 1 lần sau 1 giây ngừng thay đổi; báo khi đổi tiền tệ làm biểu thức sai là thông tin có ích; sửa cần thêm trạng thái lỗi trước + điều kiện tiêu điểm.
  - `[medium]` `[patch]` (blind) Ở ngang, cột trường và bàn phím bỏ qua inset hai bên — thanh điều hướng 3 nút nằm cạnh phải che cột phép tính — vá: bọc hàng ngang trong `SafeArea(top: false, bottom: false)`, có test inset phải 48px.
  - `[low]` `[reject]` (blind) Hướng ngang/dọc lấy từ cửa sổ thay vì ràng buộc cha — chỉ sai khi bố cục có bàn phím nằm trong khung hẹp của cửa sổ rộng, điều S11 không làm (expanded là panel không bàn phím); dùng ràng buộc lại đổi kết quả với cửa sổ gần vuông.
  - `[low]` `[reject]` (blind) Biểu thức không giới hạn độ dài — giữ phím rất lâu mới gặp; kết quả quá lớn đã báo "Số tiền quá lớn"; sửa cần thêm giới hạn mới không có trong tài liệu.
  - `[low]` `[patch]` (blind) Nhãn/giá trị semantics của ô số tiền không gắn mã ngôn ngữ như `MoneyText` (UX-DR303) — vá: `attributedLabel`/`attributedValue` với `LocaleStringAttribute` (chuỗi rỗng không gắn), có test.
  - `[low]` `[reject]` (blind) Ký tự lạ bị nuốt, Delete không làm gì, không dán Ctrl+V — con trỏ luôn ở cuối nên Delete (xoá phía sau) không có gì để xoá như mọi ô nhập; dán không có trong PRD/EXPERIENCE; nuốt ký tự để không kích phím tắt khác là chủ ý.
  - `[false]` `[reject]` (blind) Controller không nạp được số tiền sau khi tạo — không có bên dùng nào cần (S11 là 3.8); không có hành vi sai hiện tại.
  - `[false]` `[reject]` (blind) Chữ hoa/thường không đồng nhất "Số tiền, Chi" và "Amount, expense" — đúng nguyên văn bảng nhãn đọc EXPERIENCE.
  - `[low]` `[patch]` (edge) Giữ Enter phát `KeyRepeatEvent` làm `onSubmitted` chạy nhiều lần (lưu nhiều lần ở 3.8) — vá: chỉ gọi ở `KeyDownEvent`, lần lặp vẫn bị nuốt; có test.
  - `[low]` `[patch]` (edge) Phím thập phân numpad ở tiếng Việt — trùng gốc mục blind thứ hai, cùng bản vá.
  - `[low]` `[reject]` (edge) `onSetText` nhận chuỗi giá trị đọc — trùng mục blind đầu, cùng lý do.
  - `[medium]` `[patch]` (edge) Inset hai bên ở ngang — trùng gốc mục blind thứ bảy, cùng bản vá.
  - `[low]` `[reject]` (edge) Hướng lấy từ cửa sổ — trùng mục blind thứ tám, cùng lý do.
  - `[low]` `[reject]` (edge) Tổng Chi âm ở period card hiện `+` đọc "âm" — trùng mục blind thứ ba, cùng lý do.
  - `[false]` `[reject]` (edge) `semanticsLabel` rỗng làm `AttributedString` assert — không bên gọi nào truyền chuỗi rỗng (`amountSpokenLabel`/`spokenMoney` luôn có chữ); lỗi ồn ở tình huống không tới được là hành vi đúng.
  - `[low]` `[patch]` (verification) Nhãn đọc ở các chỗ đã chuyển sang `MoneyText` chưa có test — vá: test semantics ở `money_accounts_screen_test.dart` (thẻ, tổng, header âm đọc "âm … đồng", không nhãn nào có "₫") và `home_body_test.dart` (ô Thu/Chi đọc nhãn ô một lần rồi "0 đồng").
  - `[low]` `[patch]` (verification) Dấu/màu ô Thu/Chi ở period card không được ghim và golden shell cũ chỉ qua nhờ ngưỡng 0,5% — vá: test ô 0 không dấu màu `on-surface`, `PeriodCard(income: 5000000, expense: 392000)` hiện `+5.000.000 ₫` `incomeText` và `−392.000 ₫` `expenseText`; tạo lại golden `shell_compact`, `shell_expanded`, `home_offline_compact`, `household_switcher_sheet_compact`, `stale_sync_warning_compact` (Windows + Linux) và `money_accounts_compact` (Windows, khác biệt dưới ngưỡng, hình như cũ).
  - `[low]` `[patch]` (verification) Tab/Ctrl đi qua ô số tiền chưa có test — vá: test Tab chuyển tiêu điểm, Ctrl+5 không được gõ, biểu thức giữ nguyên.
  - `[low]` `[patch]` (verification) Dấu thập phân tiếng Việt với USD qua bàn phím vật lý và `setText` chưa có test — vá: `15,5` → `15.5`, `1.505` → `1505`, setText `15,5` → `15.5`.
  - `[low]` `[patch]` (verification, other) Ô Thu/Chi bằng 0 mất màu xanh/đỏ — cùng gốc mục trên; đúng quy tắc spec (không dấu → neutral), nay được test và golden ghim lại.
  - `[false]` `[reject]` (intent) Ô số tiền chưa dùng ở màn nào trong app — AC cuối của story chỉ đòi widget + golden test cho `amount-input` và bàn phím; S11 là Story 3.8; EXPERIENCE không dùng `amount-input` cho số dư ban đầu của form tài khoản, nên đọc "thành phần" là cách đọc duy nhất khớp tài liệu.
  - `[low]` `[reject]` (intent) Tiền tệ có phần lẻ không còn phím `000` (thay bằng phím thập phân) — chỉ USD/EUR (giao diện đa tiền tệ ở Epic 7); `000` ít dùng với tiền có phần lẻ; giữ cả hai cần đổi lưới 4×4 của DESIGN.
  - `[low]` `[reject]` (intent) Nhãn đọc tổng/số dư chỉ có giá trị, không có ngữ cảnh "Số dư <TK>"/"Thu kỳ này" — ngữ cảnh đến từ node `MergeSemantics` bao quanh (tên tài khoản, nhãn ô); dựng nhãn riêng cho từng chỗ là việc lớn hơn bản sửa trực tiếp.
  - `[low]` `[reject]` (intent) Mẫu định dạng ở Cài đặt (`settings_screen.dart:406`) vẫn dùng `formatMoney` — đó là câu ví dụ định dạng, không phải số tiền sổ; nằm trong câu nên không thay bằng widget được.
  - `[false]` `[reject]` (intent) "Cho lưu số âm" chỉ kiểm ở `evaluation` — lưu Giao dịch là Story 3.8; ở 3.7 bề mặt là ô số tiền không chặn số âm, đã kiểm.

## Design Notes

**Chưa có bề mặt người dùng:** story này là thành phần; S11 (3.8) là màn đầu tiên dùng nó, nên bề mặt ngoài cùng ở đây là chính widget (widget + golden test như AC yêu cầu). Không thêm bước `integration_test` mới — luồng E2E ghi Giao dịch thêm ở 3.8. Bộ test Android hiện có vẫn chạy trước PR vì các màn tài khoản/Home đổi sang `MoneyText`.

**Quyết định cho chỗ tài liệu để mở (ghi lại để 3.8 theo):**
- Phím thập phân (EXPERIENCE "thêm phím dấu thập phân", không nói chỗ): thay phím `000` khi tiền tệ có phần lẻ — giữ lưới 4×4; `000` ít dùng với USD/EUR.
- Làm tròn khi chia (UX-Q12 còn mở, tạm "làm tròn, cảnh báo"): half-even như AD-10, chỉ ở kết quả cuối, cảnh báo "(đã làm tròn)" không chặn.
- "Kết quả bằng 0" là lỗi `[ASSUMPTION]` nhưng Điều chỉnh số dư (3.13) cần 0 → cờ `allowZero`.
- Màu dòng kết quả âm: `expenseText` (UX-DR23 "mọi số âm"); dương theo tone. Dòng kết quả giữ dạng "= 392.000 ₫" (không thêm `+`), đúng AC1.
- Mốc chữ lớn 1.75 trùng mốc 175% đổi nhãn Lưu của UX-DR297; export `amountLargeTextScale` để 3.8 dùng chung.
- Phím cao tối thiểu 48 theo token DESIGN (mock 52 thua frontmatter).
- Thanh Lưu ở ngang rộng hết dưới hai cột để luôn trong màn.

```dart
// Phân số theo đơn vị nhỏ nhất, d = minorDigitsOf(currency), u = 10^d:
// a × b → (a·b) / u ;  a ÷ b → (a·u) / b ;  + − giữ nguyên.
// Kết quả cuối: n/m → half-even về số nguyên; rounded = (n % m != 0).
```

## Verification

**Commands:**
- `flutter pub get` rồi `dart run build_runner build` -- expected: không lỗi.
- `dart format --output=none --set-exit-if-changed $(git ls-files '*.dart') <file mới chưa track>` -- expected: exit 0.
- `flutter analyze` -- expected: No issues found.
- `dart run tool/check_imports.dart` -- expected: exit 0.
- `flutter test` -- expected: mọi test đạt (gồm golden Windows); golden Linux tạo/kiểm trong WSL `Ubuntu` bằng `flutter test --update-goldens <file>` rồi chạy lại.
- `npx firebase-tools@15.37.0 emulators:exec --project demo-ourmoney "flutter test integration_test --flavor dev"` trên Android emulator -- expected: đạt (màn tài khoản/Home dùng `MoneyText`).

## Auto Run Result

Status: done

**Thay đổi:** Ô số tiền có bàn phím số riêng, dùng lại được cho S11 (3.8), Điều chỉnh số dư (3.13), Ngân sách. Lõi thuần Dart `lib/domain/money/amount_expression.dart`: phím (`000`, thập phân, `+ − × ÷`, ⌫; phép tính sau phép tính thì thay thế như MM), tính biểu thức bằng phân số BigInt (nhân chia trước, `−` đầu là số âm, chỉ làm tròn kết quả cuối half-even, cờ `rounded`), lỗi có thứ tự (rỗng, bắt đầu bằng phép tính, chưa xong, quá chữ số lẻ, chia 0, quá lớn, bằng 0 khi `!allowZero`). Presentation: `AmountInputController`, `AmountInput` (khối DESIGN `amount-input`, dòng "= 392.000 ₫" theo tone, "(đã làm tròn)", lỗi thay dòng kết quả, không mở bàn phím hệ thống, nhận bàn phím vật lý, semantics ô nhập sửa được + "Xoá hết", thông báo lỗi sau 1 giây), `AmountKeypad` (lưới `7 8 9 ÷ / 4 5 6 × / 1 2 3 − / 000 0 ⌫ +`, tiền có phần lẻ thì `000` thành dấu thập phân, chữ co tối đa 1.5×, nhãn đọc từng phím, giữ ⌫ xoá hết), `AmountFormLayout` (dọc: thanh Lưu ngay trên bàn phím; từ 175%: trường + bàn phím cùng cuộn trên thanh Lưu; ngang: bàn phím bên phải). Hiển thị số tiền dùng chung: `MoneyText` (dấu `+`/`−` theo loại, màu theo dấu, tabular, nhãn đọc dựng từ giá trị có gắn ngôn ngữ) và `spokenMoney`/`amountSpokenLabel` ("Chi 392.000 đồng"); thẻ Tài khoản tiền, header nhóm, dòng Tổng, period card ở Home chuyển sang `MoneyText`.

**File:**
- `lib/domain/money/amount_expression.dart` (mới) — phím, tính biểu thức, lỗi, `amountExpressionOf`.
- `lib/domain/money/money_format.dart` — `formatMoneyNumber`; `formatMoney` dựng trên nó, hành vi không đổi.
- `lib/presentation/common/money_text.dart`, `money_speech.dart` (mới) — `AmountTone`, `formatSignedMoney`, `MoneyText`, nhãn đọc.
- `lib/presentation/amount/{amount_input_controller,amount_input,amount_keypad,amount_form_layout}.dart` (mới) — controller, ô, bàn phím, bố cục.
- `lib/presentation/accounts/{account_card,account_group_header,account_sections}.dart`, `lib/presentation/home/period_card.dart` — dùng `MoneyText`.
- `lib/l10n/app_vi.arb`, `app_en.arb` — 35 key mới (nhãn, nhãn đọc, lỗi, phím).
- Test: `test/domain/money/amount_expression_test.dart`, `money_format_test.dart`, `test/presentation/common/money_text_test.dart`, `test/presentation/amount/*` (widget, bố cục, so token DESIGN.md, 6 golden × Windows/Linux), `money_accounts_screen_test.dart`, `home_body_test.dart`; `test/support/{long_text_localizations,theme_harness}.dart`; golden shell/household/sync/accounts tạo lại.

**Review:** 30 phát hiện (high 0, medium 2, low 23, false 5).
- Đã vá 9 nhóm (1 medium, 8 low): inset hai bên ở bố cục ngang (medium); phím thập phân numpad luôn là dấu thập phân; Enter giữ chỉ gửi một lần; semantics ô số tiền gắn mã ngôn ngữ; lỗi quá chữ số lẻ dạng plural (`₫ không có phần thập phân`); test nhãn đọc ở các chỗ đã chuyển; test dấu/màu period card + tạo lại golden; test Tab/Ctrl; test dấu thập phân tiếng Việt với USD qua bàn phím vật lý và setText.
- Không hoãn mục nào.
- Bác bỏ 16 mục (lý do từng mục ở Review Triage Log). Chính: `onSetText` nhận chuỗi đọc chỉ hỏng với công cụ tự ghép văn bản (Voice Access); "1 US dollars"; thông báo lỗi khi đổi tiền tệ; hướng lấy từ cửa sổ; không giới hạn độ dài; không dán Ctrl+V (không có trong tài liệu); tổng Chi âm ở period card chưa tới được; USD mất phím `000` (quyết định spec, giữ lưới 4×4); nhãn tổng/số dư lấy ngữ cảnh từ node bao quanh; ô chưa dùng ở màn nào (S11 là 3.8).

**Đề xuất review tiếp: không** (`followup_review_recommended: false`): bản vá có 0 high, 1 medium, 8 low.

**Kiểm chứng (2026-12-01, sau bản vá):**
- `dart format --set-exit-if-changed`: exit 0. `flutter analyze`: No issues found. `dart run tool/check_imports.dart`: OK.
- `flutter test` (Windows): 2290 đạt, 1 bỏ qua (có từ trước). Golden Linux: subagent tạo và kiểm trong WSL `Ubuntu` (Flutter 3.50.1), test các file đã sửa đạt.
- Android `emulator-5554` với Firebase Emulator (`demo-ourmoney`): `flutter test integration_test --flavor dev` đạt 45/45.
- Không đổi Functions/Rules nên không chạy test npm; chưa chạy `/security-review` và E2E web — bước pre-PR của pipeline.

**Rủi ro còn lại:**
- Chưa màn nào dùng ô số tiền; 3.8 phải: dùng `AmountFormLayout` + `amountLargeTextScale` cho nhãn "Lưu" từ 175%, nút "Ẩn bàn phím số", ẩn bàn phím khi trường khác có tiêu điểm, panel expanded không bàn phím, lý do Lưu tắt bằng `amountExpressionErrorMessage(empty)`.
- `onSetText` thay toàn bộ biểu thức bằng chuỗi nhận được; công cụ ghép văn bản từ giá trị đọc (Voice Access) sẽ ra số sai.
- Ô Thu/Chi ở Home khi bằng 0 nay màu `on-surface` (trước xanh/đỏ) theo quy tắc "không dấu → trung tính".
- Bản sao repo trong WSL `~/om` (ngoài repo) còn lại sau khi tạo golden Linux.
