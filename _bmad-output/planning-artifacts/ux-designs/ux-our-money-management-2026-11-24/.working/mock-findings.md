# Findings from key-screen mock rendering (2026-11-25)

Reported by the mock renderers. Resolve in the spines during "Layout extracted, artifacts promoted". User decisions already made are marked **DECIDED**.

## Decided by user
- **DECIDED** UX-Q4: Reports has top tabs Báo cáo · Xu hướng · Ngân sách.
- **DECIDED** Every negative balance (account, group header, totals) uses `expense-text` with "−" (fix account-group-header token).
- **DECIDED** Private fund label for others: "Quỹ riêng của Lan" / EN "Lan's private fund" (picker and Book rows). Never the fund name.
- **DECIDED** All 9 mocks approved as visual references.

## Inconsistencies to fix in spines (mechanical; follow mocks where the mock followed the spine's intent)
1. `period-selector` row lists Home, but Home shows only a static Period label → drop Home from that row.
2. `transfer-tag` label: DESIGN says "Chuyển khoản"; vocabulary says Internal transfer → tag text "Chuyển khoản nội bộ" / "Internal transfer".
3. Owner's own Private fund badge: name on the card line + lock badge "Quỹ riêng"/"Private fund" (as in key-home-mobile).
4. `account-card` has a type subtitle line (Bank account, E-wallet, Credit card, Shared fund…) → add to DESIGN.
5. Template chip subtitle = amount (if any) · Money account.
6. The owner's own Private fund counts in the owner's own totals and Period figures; only others' are excluded.
7. Dark `primary-fixed` #9CF2E8 is bright in dark mode → keep [ASSUMPTION], note to verify.
8. "N transactions pending sync" line on Home: top of content under the offline banner, non-interactive (as mocked) → specify.
9. Desktop Book: Pending sync pill sits under the Type label; "Just added" under the date with focus ring (no tint token) → specify.
10. S14 summary: five tiles + large closing balance in one summary-card → specify; results strip in table footer (keyboard order: summary card, filters, table, results strip) → align keyboard order text.
11. Fee shown as a sub-line "Fee −₫3,300" under the transfer amount (Book rows, desktop table) → close UX-Q25 interim as decided by mocks unless contradicted.
12. User data (fund names, categories) are not translated (FR-44); mocks use English sample data for readability only — note once.
13. Bottom nav on level-2 screens (Money accounts, card detail): keep visible with Household active; hidden on S11 record form and full-screen edits → specify.
14. Batch action bar on compact width: two rows (✕ + "N selected" / actions) → update DESIGN.
15. Disabled checkbox reason for rows touching another's Private fund: "Không sửa hàng loạt được giao dịch có Quỹ riêng của Lan".
16. Day note accent colour: user-chosen from a small palette — undecided → keep [ASSUMPTION] (use chart palette subset?) or open question.
17. Filter chips include "Khoảng thời gian / Date range".
18. "Counted as expense" (FR-50) tag on account-card, next to "Not in totals" → add to DESIGN row-tag/account-card.
19. Hidden accounts group "Đã ẩn (N)" collapsed at the end of Money accounts → specify.
20. Net-worth chart: no y-axis labels; values in legend + "View as table"; scope caption "Excludes other members' Private funds".
21. Credit card S27 order: Outstanding, Payable, Pay button, Card block (payment account, statement day, payment day), Running installments (Edit / Pay off early), Recent transactions; figures in on-surface; term "Tài khoản thanh toán / Payment account".
22. FR-53 "x/n paid" counts a part once it falls due in a closed statement, while that part may still be inside the unpaid Payable → note for PM (with UX-Q20).
23. Record form: Category and Money account stacked full-width; Save bar directly above the open keypad; offline shown by offline-banner (neutral), never an amber pill; fee field is a plain amount field with its own Category (default "Phí"); fee line copy "Ghi là khoản Chi của <tài khoản nguồn>"; To picker lists other members' default Private funds in a last group "Quỹ riêng của thành viên khác", row "Quỹ riêng của Lan · Ẩn tên và số dư"; source account stays listed in the To picker but is disabled.
24. Category picker grid 4 columns; list fallback at large text.
25. Amount error copy: "Chưa xong — bỏ dấu + ở cuối hoặc gõ tiếp" (EN "Incomplete — remove the trailing + or keep typing"); Save disabled with reason.
26. Reports breakdown tab order: Danh mục · Tài khoản tiền · Quỹ · Người tạo (spine order wins).
27. Category breakdown has an Income/Expense switch (FR-24 covers both) → add.
28. FR-50 line and the "Phí" Category in the Category chart: FR-50 lines use `chart-line`-style neutral? → decide colour rule: categories beyond 8 cycle; FR-50 destination lines are grouped under one "Chuyển khoản tính như Chi" line using chart-8 pattern? → leave [ASSUMPTION] with a concrete interim rule.
29. Tapping a Category row in the breakdown expands it; its trend opens from an explicit "Xem xu hướng" action inside the expanded row.
30. Budget: edit is a level-2 screen (back + title, no bottom nav); Categories without a budget listed below with "Chưa đặt"; budget-bar scales to max(spent, budget) with a 2 px gap between in-budget (jade) and over (expense) parts; total budget row at top; the adjustment toggle (HV-18) lives on the Báo cáo tab and also applies to Budget actuals — state it.
31. Export sheet: Excel / CSV; range Kỳ đang xem / Toàn bộ dữ liệu / Tuỳ chọn.
32. Period range picker sheet: Tuần / Tháng (Kỳ) / Năm / Tuỳ chọn.
33. Mobile Book ⋮ menu holds Export and Notes list shortcut; placement → specify or leave open.
