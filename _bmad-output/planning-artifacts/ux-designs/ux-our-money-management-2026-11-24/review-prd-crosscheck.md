---
title: PRD cross-check — EXPERIENCE.md + DESIGN.md vs PRD (final 2026-11-25)
reviewed: 2026-11-25
spine: EXPERIENCE.md (draft 2026-11-25), DESIGN.md (draft 2026-11-25)
prd: ../../prds/prd-our-money-management-2026-11-24/prd.md (final 2026-11-25) + addendum.md
memlog overrides honoured: Key Flows limited to UJ-1/2/3/5; other P1 flows as HV behaviour tables; placements A–M; Private fund visible to fund owner only; plain-dong amount unit; colour theme A
---

# PRD cross-check

## Summary

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 2 |
| Medium | 10 |
| Low | 14 |

Severity is set by downstream impact: **high** means architecture or epics would build wrong numbers or the wrong data model; **medium** means a P1 surface or rule is missing, or contradicts the PRD in a way a story would copy; **low** means wording, a cross-reference, a small missing state, or an inconsistency inside the spine.

**What holds up well:** the new Fund model (Fund = Money account type, no Fund field or chip, Private fund inner Income/Expense hidden, transfers shown as unnamed "Quỹ riêng", Q15 transfer-into only) is applied consistently in EXPERIENCE, including the privacy table, filters, copy, batch edit, export and import. Internal transfers have no Category or Fund and carry a fee. Installments apply to credit cards only and record the whole amount on the purchase date. Cross-currency transfers follow FR-11 (source amount, rate, destination amount; either one recalculates the other; fee in the source currency). Viewer is read-only with buttons hidden. App lock, offline, pending sync (recorder's device only), sign-out and account deletion (CR-10, public page, two steps) are all covered. No P2/P3 feature is designed as P1: FR-18, FR-28/29, FR-32, FR-47, FR-27, FR-33–35 and AI are absent or marked as later phases, and the one P3 state (read-only Shared fund over the limit) is labelled "Từ P3". Key Flow titles and steps match PRD UJ-1/2/3/5, with one stale note (M3).

---

## High

### H1 — Carry-over is folded into every summary card, including Reports and the S14 per-account cards
- **Spine:** EXPERIENCE §Component Patterns › `{components.summary-card}` (used in "Period card (Home), tổng của Book, Reports, thẻ tóm tắt S14"); HV-9.
- **PRD:** FR-54 (bullets 3 and 6); FR-24; FR-26.
- **Quote (spine):** "Khi Carry-over bật, Còn lại gồm phần chuyển sang (FR-54)." HV-9: "Còn lại của Period card gồm phần chuyển sang."
- **Quote (PRD):** "Dòng chuyển sang hiện ở cách xem Ngày, Lịch và Tổng kết; cách xem Tuần và Tháng không có dòng này." / "Dòng chuyển sang không tính vào báo cáo Thu/Chi (FR-24) hay Ngân sách (FR-26)."
- **Problem:** The rule is attached to the shared component, so it applies to the Reports summary (S16), the filter totals and the per-account cards (S14). This contradicts FR-54, which keeps carry-over out of reports and budgets and limits it to the Day, Calendar and Summary views. The Home Period card is not a Book view, so including carry-over there goes beyond the PRD. A developer building one summary-card widget would carry the wrong number into Reports.
- **Fix:** Move the carry-over rule off the component and onto the surfaces FR-54 names: Book › Ngày, Lịch, Tổng kết. State explicitly that Reports, Budget, Book › Tuần/Tháng, the S14 per-account cards and filter totals exclude it. Decide whether the Home Period card follows Book › Tổng kết (include) or Reports (exclude). Mark that choice `[ASSUMPTION]` and add it to the open questions.

### H2 — The target of a transfer into another member's Private fund is undefined when that member has more than one (UX-Q11)
- **Spine:** EXPERIENCE §Quyền riêng tư table, row "Bộ chọn Tài khoản tiền (S11)"; HV-17; §Câu hỏi mở UX-Q11.
- **PRD:** FR-13 (Q15 bullet); addendum §4 (opaque ID on the transfer), §5.
- **Quote (spine):** "Chỉ ở **Đích** của Chuyển khoản: "Quỹ riêng · Lan" (khoá, không tên, không Số dư)" and UX-Q11 "Hai Quỹ riêng của cùng một người … đều hiện "Quỹ riêng · Lan": người ghi phân biệt thế nào (hay gộp thành một đích)?"
- **Quote (PRD):** "chọn đích hiện là "Quỹ riêng" của người đó, không thấy tên và Số dư"
- **Problem:** A transfer has to land in one specific account, because the owner's Fund balance changes. If Lan has two Private funds, the spine has no way for Minh to pick one, and "gộp thành một đích" has no defined landing account. This choice decides the data model and the server-side privacy design: per-member opaque handle or per-fund opaque ID, and whether the count of private funds leaks. Architecture needs it settled first. The labels are also inconsistent: the picker shows "Quỹ riêng · Lan" (owner named), while the resulting row is "Techcombank → (khoá) Quỹ riêng" (no owner). PRD §3 says the label is "Quỹ riêng" with no name.
- **Fix:** Escalate UX-Q11 to the PM as a phase-blocker. Options: (a) one entry per Private fund, shown as an opaque "Quỹ riêng 1/2 · Lan" (leaks the count); (b) one entry per member, landing in a fund the owner nominates as the inbox (needs an FR-13 setting). Then make the Book row label match the picker, with or without the owner's name, and tie it to PRD §3 wording.

---

## Medium

### M1 — DESIGN.md says transfers never count in Income/Expense totals, which contradicts the FR-50 exception
- **Spine:** DESIGN §Colors › Transfer bullet; §Do's and Don'ts row 3; summary-card caption "Internal transfers excluded". Also EXPERIENCE §Voice and Tone, "Nên" example.
- **PRD:** §3 Chuyển khoản nội bộ; FR-50; FR-24; FR-25.
- **Quote (spine):** "không bao giờ vào tổng Thu/Chi" (DESIGN Transfer) / Don't: "cộng Chuyển khoản vào tổng" / Voice: "Không gồm Chuyển khoản nội bộ" (*Internal transfers excluded*).
- **Quote (PRD):** "Không tính là Thu hay Chi, **trừ một ngoại lệ**: chuyển vào Tài khoản tiền đã bật Chuyển khoản tính như Chi được tính là Chi trong báo cáo (FR-50)."
- **Problem:** EXPERIENCE's summary-card already uses the right caption ("…trừ Chuyển khoản tính như Chi"). DESIGN, and the Voice example, state an absolute rule a developer would enforce. That would break UJ-3 step 9, where the insurance transfer is counted as Expense.
- **Fix:** In DESIGN, reword to "không vào tổng Thu/Chi, trừ Chuyển khoản tính như Chi (FR-50)" and soften the Don't the same way. Give the transfer-as-expense label its own visual (EXPERIENCE "Tính như Chi" tag; add to O-7). Make the Voice example match the summary-card caption.

### M2 — The Money Manager precedence rule is restated wrongly
- **Spine:** EXPERIENCE §Foundation, row "Quy tắc ưu tiên"; also the §Hành vi theo Money Manager intro.
- **PRD:** §0 "Quy tắc Money Manager" (items 1–3); addendum §11 (Android 4.13.3).
- **Quote (spine):** "khi logic khác nhau thì theo hành vi hiện tại của Money Manager, trừ các khác biệt có chủ đích PRD đã ghi"
- **Quote (PRD):** "1. Điều PRD đã ghi rõ thắng … 2. Với chi tiết PRD chưa viết của một tính năng chung, theo Money Manager bản Android 4.13.3 … 3. Quy tắc này không quyết thay cho phần riêng của OurMoney"
- **Problem:** As written, the spine lets Money Manager override any explicit PRD rule that is not tagged as a "deliberate difference". Examples: installments as Chi on the purchase date, the decimal digits rule, server-side enforcement. The spine also says "hành vi hiện tại" (current behaviour) where the PRD pins version 4.13.3, and it drops item 3 (OurMoney-only features). Stories citing the spine could reopen settled PRD rules.
- **Fix:** Copy the PRD's three-step order verbatim: PRD-explicit wins → MM 4.13.3 fills gaps in shared features → never for Household, Roles, Private fund, Plans or AI.

### M3 — UJ-2 still carries the stale "350+42" note and UX-Q1 is still open
- **Spine:** EXPERIENCE Key Flows UJ-2 step 4; §Câu hỏi mở UX-Q1.
- **PRD:** UJ-2 Diễn biến; memlog line 75 ("UX-Q1 resolved").
- **Quote (spine):** "(PRD UJ-2 ghi `350+42`; theo quy tắc đơn vị đồng, chuỗi đó là 392 ₫ — §Câu hỏi mở UX-Q1.)"
- **Quote (PRD):** "gõ `350000+42000` trong ô số tiền (phím `000` giúp gõ nhanh; ô hiểu theo đồng), ô tự cộng và hiện 392.000 ₫"
- **Problem:** The PRD was fixed, but the Key Flow and the open questions still say it is wrong, so a reader of the spine sees a PRD conflict that no longer exists. The keystrokes themselves already match the PRD.
- **Fix:** Delete the parenthetical in UJ-2 step 4. Mark UX-Q1 resolved (or remove it), citing the PRD UJ-2 edit.

### M4 — The tentative display of a negative Income/Expense breaks the sign-as-type convention and the PRD wording
- **Spine:** EXPERIENCE §Câu hỏi mở UX-Q3; HV-5; §Accessibility Floor ("Thu/Chi luôn có dấu +/−"); DESIGN O-7.
- **PRD:** FR-14 (Số tiền âm, "theo Money Manager"); §0 MM rule.
- **Quote (spine):** "Chi âm hiện `+25.000 ₫` màu chữ `{colors.income-text}` trong Danh mục Chi của nó `[ASSUMPTION]`"
- **Quote (PRD):** "ví dụ Chi −25.000đ làm giảm tổng Chi của Danh mục đó … (Theo Money Manager.)"
- **Problem:** The spine uses + and income colour to mean Income, and calls that the non-colour cue (accessibility). A refund shown as "+25.000 ₫" in income green reads as Income on screen and to a screen reader. The PRD calls it "Chi −25.000đ", and the MM rule says to copy Money Manager's display, not invent one.
- **Fix:** Default to the PRD/MM reading. Show the row as an Expense with a negative value. Pick one format and apply it everywhere (for example "−(−25.000 ₫)" is clumsy, so prefer an Expense row with "−25.000 ₫" and a "Hoàn tiền" label, or whatever MM 4.13.3 shows, to be checked on the family's device). Have the screen reader say "chi âm" / "hoàn tiền". Keep UX-Q3 open only for the MM verification.

### M5 — Edit and delete rights on transactions involving someone else's Private fund are not specified in S12
- **Spine:** EXPERIENCE §State Patterns (role rows); S12; HV-17; §Quyền riêng tư table.
- **PRD:** FR-13 (Q15 bullet); FR-5 (Owner normally edits all transactions).
- **Quote (PRD):** "Chủ Quỹ ghi, sửa, xoá mọi Giao dịch có Quỹ riêng của mình. Thành viên được ghi khác có thể ghi một Chuyển khoản **vào** … sửa hoặc xoá Chuyển khoản do chính mình tạo; không ghi được Chuyển khoản ra …"
- **Quote (spine):** HV-17 "Người tạo sửa/xoá được Chuyển khoản của mình; ⇄ bị tắt" (it covers only the creator of a transfer in).
- **Problem:** Two cases are unspecified. First, a transfer **out of** Lan's Private fund (created by Lan) is visible to Minh. Minh is Owner and can edit every transaction elsewhere, but here S12 must give him no edit, delete or copy actions. Copy has a rule (FR-51); edit and delete do not. Second, the fund owner (Lan) can edit or delete transfers **into** her fund that Minh created. HV-17 does not say so. Without this, a story will either show the Owner actions the server rejects, or hide actions from the fund owner.
- **Fix:** Add a row to the privacy table or State Patterns: "S12 actions on a transfer touching another member's Private fund". Creator of a transfer in: edit and delete, with the destination locked to "Quỹ riêng". Anyone else, including the Owner: read-only, actions hidden, with the reason given. Fund owner: full actions on every transaction of the fund.

### M6 — Android widget kinds are left open, though the PRD hands that decision to UX
- **Spine:** EXPERIENCE HV-14 (row "Ghi nhanh"); UX-Q10; S38/S39. DESIGN has no widget component (O-7).
- **PRD:** FR-22 (P1, Android) `[ASSUMPTION: các kiểu widget cụ thể do UX chốt theo 3 kiểu widget của Money Manager]`; §9.1 parity list.
- **Quote (spine):** "Bộ kiểu widget cụ thể: §Câu hỏi mở UX-Q10."
- **Problem:** Widgets are a P1 parity item that SM-1 depends on, and the PRD explicitly delegates the set and sizes to UX. Leaving them open leaves an epic without a spec: sizes, which buttons, how templates appear, the transparency control.
- **Fix:** Close UX-Q10 by listing the three Money Manager 4.13.3 widget kinds and mapping each to S38/S39 (contents, size, tap targets, locked state, Viewer state). Add a minimal widget entry to DESIGN, or state explicitly that it uses the system widget surface with the existing tokens.

### M7 — The FR-1 email/password path has no surface
- **Spine:** EXPERIENCE S1 (Đăng nhập → UJ-1 only); UJ-1 step 1 (Google).
- **PRD:** FR-1; §4.1.
- **Quote (PRD):** "Người dùng có thể đăng nhập bằng Google hoặc email/mật khẩu"
- **Problem:** Only Google sign-in is walked through. Email sign-up, email verification (if any), forgot password, and wrong-password or locked-account states are absent. Lan, or any non-Google user, would also reach S4 and S8 this way. The public delete page (S8) also needs sign-in for users who have already uninstalled the app.
- **Fix:** Add a short behaviour table for S1: options; email sign-up; forgot password (email link); error states; where S4 and S8 land after sign-in. Put choices the PRD does not settle (verification) under `[ASSUMPTION]`.

### M8 — No surface for re-declaring a running installment plan on an imported Expense
- **Spine:** EXPERIENCE HV-20 ("Trả góp đang chạy (S27 — nhập n và số phần đã trả)"); HV-1 (only creating an installment at record time in S11).
- **PRD:** FR-30 ("kế hoạch Trả góp đang chạy (n và số phần đã trả)" must be re-entered); FR-53; UJ-3 (installment "đã trả 3/6").
- **Problem:** HV-20 links to S27, but neither S27 nor HV-1 defines how to attach a plan to an **existing** imported Expense: selecting the transaction, entering n, and how "already paid" relates to FR-53's rule that x/n is derived from closed statement cycles. UJ-3's climax (card amount due matches the statement) depends on this for the family's existing fridge installment.
- **Fix:** Add an HV-1 row "Gắn Trả góp cho khoản Chi đã có". Entry points: S12 of the Expense on a credit card, and the HV-20 link. Fields: n, plus paid parts, either pre-computed from the purchase date and statement day and editable, or entered directly. Flag the conflict with FR-53's derivation for the PM.

### M9 — The long-unsynced warning on iPhone Safari is still open (data-loss risk)
- **Spine:** EXPERIENCE §Đồng bộ & offline (row "Safari iPhone"); placement K; UX-Q6.
- **PRD:** addendum §10 (Lưu trữ offline); NFR-1; §11 risk (iPhone on web).
- **Quote (PRD addendum):** "app nên cảnh báo khi còn Giao dịch chưa đồng bộ lâu."
- **Problem:** Placement K only shows a one-time tip. If Safari evicts IndexedDB while a transaction is still unsynced, the app breaks NFR-1, and Lan is the SM-1 user on this platform. The trigger, threshold and surface are undefined.
- **Fix:** Close UX-Q6 with a concrete rule, for example: a transaction pending for at least N hours on Safari (not installed to the home screen) raises the Home pending line to an error-style banner with "Mở khi có mạng để đồng bộ" and the add-to-home-screen hint. Tag N `[ASSUMPTION]`.

### M10 — Transfer fee: row display and fee Category are undefined
- **Spine:** EXPERIENCE S11 ("phí + tỷ giá + số tiền đích (tab Chuyển khoản)"); `{components.transaction-row}`; DESIGN O-7 ("phí chuyển khoản trên hàng Chuyển khoản").
- **PRD:** FR-14 (Phí chuyển khoản, `[ASSUMPTION: khoản phí vào Danh mục Chi "Phí" có sẵn trong bộ mặc định, đổi được]`); FR-24; UJ-3.
- **Problem:** The fee is its own Expense of the source account, so it changes Book totals, the S14 per-account card and Reports. The spine does not say whether it appears as a separate Expense row, an inline sub-line on the transfer row, or both. It also does not say where the fee Category can be changed, though the PRD says "đổi được". UJ-3 step 5 depends on Minh seeing the 3,300 ₫ fee.
- **Fix:** Decide the row treatment, for example a transfer row with a "+ phí 3.300 ₫" sub-line, plus a linked Expense row "Phí" that opens the parent transfer. Expose the fee Category in S11 as a collapsed field next to the fee amount. Specify that edit or delete follows the transfer (FR-14).

---

## Low

### L1 — Joining by invite code has no surface
- **Spine:** S4 "Nhận Lời mời (deep link)"; S21 shows "link + mã".
- **PRD:** FR-4 "Lời mời (link hoặc mã)".
- **Problem:** A code is generated, but there is nowhere to type it in (for example from the household switcher, "Tham gia Hộ bằng mã").
- **Fix:** Add a code-entry entry point in S9, the switcher, next to "Tạo Hộ mới", leading to the same S4 states.

### L2 — PIN setup and first-launch language default are unspecified
- **Spine:** S6, S34 (Bảo mật); Foundation (language).
- **PRD:** FR-2; FR-43 ("lần đầu mở app, ngôn ngữ mặc định theo ngôn ngữ thiết bị … ngôn ngữ thiết bị chưa hỗ trợ mặc định tiếng Việt" in P1).
- **Fix:** Add one State row for PIN setup (enter, confirm, choose re-lock timeout, enable biometrics) and one Foundation line for the first-launch language rule.

### L3 — No entry point to unhide hidden Money accounts or unarchive Funds
- **Spine:** HV-15 (Ẩn), State "Quỹ đã lưu trữ" ("Chủ hộ/chủ Quỹ bỏ lưu trữ được").
- **PRD:** FR-7 (Ẩn); FR-13 (Lưu trữ Quỹ, bỏ lưu trữ).
- **Problem:** The spine says hidden or archived items leave the pickers, but not where the Owner or fund owner finds them to undo that.
- **Fix:** Add a collapsed "Đã ẩn / Đã lưu trữ" group at the end of S24 and S29, next to the S28 entry.

### L4 — Account deletion details: menu path and the "Thành viên cũ" label
- **Spine:** S34 list ("… Sign out (FR-1) · Delete account (FR-31)"); HV-21; `{components.transaction-row}`.
- **PRD:** FR-31 ("ở Cài đặt → Tài khoản"; "tên Người tạo đổi thành "Thành viên cũ"").
- **Fix:** Group Sign out and Delete account under a "Tài khoản" section in S34 to match the PRD path, keeping it within 3 taps. Add to the transaction-row rule that Người tạo shows "Thành viên cũ" for deleted users (while members who left keep their name, FR-6).

### L5 — The "not including others' Private funds" caption depends on knowing those funds exist
- **Spine:** §Quyền riêng tư, last paragraph: "Chú thích chỉ hiện khi Hộ có ít nhất một Quỹ riêng của người khác `[ASSUMPTION]`".
- **PRD:** FR-13 ("app ghi rõ trên báo cáo rằng con số không gồm Quỹ riêng của người khác"; enforced server-side); addendum §4.
- **Problem:** Showing the caption conditionally needs the viewer's client to know that other members' Private funds exist, which the addendum's server-side design tries to keep private. The PRD does not ask for it to be conditional.
- **Fix:** Always show the caption on the summary cards FR-13 names, or tie it only to data the viewer can already see (for example, at least one visible transfer labelled "Quỹ riêng").

### L6 — Recurring transfers and Templates targeting another member's Private fund are undefined
- **Spine:** §Quyền riêng tư row "Mẫu, gợi ý ghi chú, Recurring" (others "never see" them); HV-17.
- **PRD:** FR-13 ("Giao dịch định kỳ (FR-17) có Quỹ riêng chỉ do thiết bị của chủ Quỹ sinh; Mẫu … dùng Quỹ riêng chỉ chủ Quỹ thấy"); Q15 (transfer in allowed).
- **Problem:** Minh may set up a monthly allowance into Lan's Private fund. Under the spine, Minh would not see his own rule, and only Lan's device would generate it. That needs a PM call.
- **Fix:** Add an open question, and either block private-fund destinations in S31/S32 for non-owners or define the behaviour.

### L7 — "Net" in DESIGN.md instead of "Còn lại"
- **Spine:** DESIGN §Colors (Jade: "con số Net trên thẻ Kỳ ở Home"), §Typography (Currency: "Net của Kỳ"), summary-card ("Net this Period").
- **PRD:** §3 / FR-25 "Còn lại". EXPERIENCE already calls *Net* drift (*Remaining*).
- **Fix:** Replace "Net" with "Còn lại" / *Remaining* in DESIGN.

### L8 — DESIGN's per-account summary-card lists only "Transfers out"
- **Spine:** DESIGN summary-card: "thẻ Opening / Income / Expenses / Transfers out / Closing".
- **PRD:** FR-7 formula "± Chuyển khoản nội bộ". EXPERIENCE says "Chuyển khoản ra/vào".
- **Problem:** Without "Transfers in" the card does not add up for an account that receives transfers, which would break UJ-3's eye-check.
- **Fix:** Use "Transfers in / Transfers out" (or a signed "Transfers") to match EXPERIENCE.

### L9 — The role label "Recorder" does not match the PRD's English role id "editor"
- **Spine:** EXPERIENCE vocabulary table (Owner / Recorder / Viewer); DESIGN.
- **PRD:** §3 "Người ghi (editor)".
- **Fix:** Keep "Recorder" as the English UI label if the user prefers it (memlog assumption), but note that the code and API role id is `editor` per the PRD, so stories do not invent a third name.

### L10 — "Thông báo đẩy là P2" is inaccurate
- **Spine:** EXPERIENCE §Interaction › "Không dùng": "thông báo chuông trong app (thông báo đẩy là P2)".
- **PRD:** FR-56 (P1; on the web it is a push notification from the server); FR-28/29 are P2.
- **Fix:** Reword to "nhắc Giao dịch định kỳ và cảnh báo Ngân sách là P2 (FR-28, FR-29)".

### L11 — DESIGN cites the wrong PRD section for user-chosen Income/Expense colours
- **Spine:** DESIGN §Colors intro and contrast rules: "PRD … (§4.5)", "(PRD §4.5)".
- **PRD:** FR-25 in §4.7.
- **Fix:** Cite FR-25.

### L12 — Adjustment-exclusion toggle scope is unspecified
- **Spine:** HV-18, row "Báo cáo" (toggle in Reports, default off, per session).
- **PRD:** FR-8 ("có thể loại khỏi báo cáo Thu/Chi"); FR-26 (budget actuals follow report rules).
- **Fix:** State whether the toggle also affects Budget actuals in Reports, Book › Tổng kết, the Home Period card and the widget. The suggestion is Reports and Budget only, with the toggle state shown in the caption.

### L13 — Fund breakdown content and debit card display are underspecified
- **Spine:** S16 tab Quỹ; HV-15 (S24/S25 debit card); future-dated recurring rows.
- **PRD:** FR-24 ("Báo cáo theo Quỹ … Thu, Chi của từng Quỹ, và tiền nạp vào, rút ra"); FR-7 (debit card deducts from the linked account); FR-17 ("hiện trước như Giao dịch có ngày trong tương lai").
- **Fix:** State that the Fund tab shows four columns (Thu, Chi, Nạp, Rút). Say how a debit card appears in S24 (no own balance, or linked balance) and the visual treatment of future-dated rows (add to DESIGN O-7).

### L14 — Inconsistencies between the two spine files
- **Spine:** (a) transaction-row line order: EXPERIENCE "Dòng 1: … "Nguồn → Đích" với Chuyển khoản; Dòng 2: ghi chú" vs DESIGN "tiêu đề "Internal transfer" + transfer-tag, dòng 2 "Nguồn → Đích"". (b) private-fund-badge scope: EXPERIENCE also uses it for the owner's own Private fund (with name), while DESIGN says no name and only on others' funds. (c) breakpoints: DESIGN "Mobile (< 640px)", account-card "ba cột từ 640px" vs EXPERIENCE 600 / 840 dp.
- **PRD:** n/a (internal consistency).
- **Fix:** Pick one rule for each and apply it in both files. For (b), add an `owner` variant of private-fund-badge in DESIGN.

---

## Coverage matrix (P1 items without a gap)

FR-3, FR-5, FR-6, FR-8, FR-9, FR-10, FR-11, FR-12, FR-15, FR-16, FR-17, FR-19, FR-20, FR-21, FR-23, FR-25, FR-26, FR-30, FR-31, FR-36, FR-44, FR-45, FR-50, FR-51, FR-52, FR-53 (except M8), FR-55, FR-56, FR-57, CR-1, CR-2, CR-3, CR-10, NFR-1, NFR-2, NFR-3, NFR-11 each have a surface (S-id) and behaviour (UJ, HV or State). The gaps are the ones listed above: FR-1 (M7), FR-2/FR-43 (L2), FR-4 (L1), FR-7/FR-13 (L3, L13), FR-14 (M10), FR-22 (M6), FR-24 (L13), FR-54 (H1).
