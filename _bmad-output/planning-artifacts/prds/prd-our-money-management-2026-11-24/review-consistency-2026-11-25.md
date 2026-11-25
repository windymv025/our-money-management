# Consistency review: PRD OurMoney after the Money Manager parity update (2026-11-25)

**Scope:** `prd.md`, `addendum.md`, and `.memlog.md` from "Update run started (2026-11-25): Money Manager parity" onward. The review checks internal contradictions and broken cross-references only. It does not judge product choices.
**Latest decision applied as baseline:** P1 ships to the family once, when it is complete; no staged builds (memlog, last entry).

## Verdict

**Not ready for handoff to UX, architecture or epics.** One critical finding and four high findings must be fixed first. They involve the P1 release plan, how Quỹ (funds) behave now that Chuyển khoản nội bộ (internal transfers) carry no Fund, multi-currency transfers, and credit-card installments. The other findings can be fixed in one polish pass.

**What passed:**
- FR numbering runs FR-1…FR-57 with no duplicates or gaps.
- Every FR/CR/NFR/SM/Q/UJ reference points to an existing ID.
- The P1/P2/P3 FR lists in §9 cover every FR exactly once and match the FR headings.
- No "chỉ VND" (VND only) or "P1–P2 cố định VND" (VND fixed in P1–P2) text is left. FR-3, the §3 glossary, addendum §3 and §9 are clean.
- The FR-26/FR-29 split is consistent: FR-26 budgets are P1, FR-29 alerts are P2, and §4.8 says the same.
- §5 rows for trend, Excel, budget and currency match FR-24, FR-26, FR-11 and FR-31.
- The FR-50 exception is restated wherever totals are defined: §3, FR-14, FR-24, FR-25.

| Severity | Count |
| --- | --- |
| Critical | 1 |
| High | 4 |
| Medium | 8 |
| Low | 9 |

---

## Critical

### C-1. §11 and §13 still mitigate P1 scope risk with staged testing-track builds
- **Location:** §11 Risks, row "Phạm vi P1 lớn hơn nhiều…"; §13, "Lộ trình và chỉ số" (roadmap and metrics) bullet "§11 — …"; also §1.1 principle 1.
- **Quote:** §11: "Phát hành P1 thành nhiều bản trên kênh thử nghiệm, ưu tiên tính năng gia đình dùng hằng ngày; cổng SM-1 giữ nguyên `[ASSUMPTION]`". §13: "§11 — Phát hành P1 thành nhiều bản trên kênh thử nghiệm để giảm rủi ro phạm vi P1 lớn."
- **Problem:** This contradicts the owner's latest decision: "ship to the family once, when P1 is complete … no staged builds. Replaces the [ASSUMPTION] of several testing-track builds in sec.11; the risk vs principle 1 'Ra mat nhanh' is accepted." Epic and sprint planning would build an incremental release plan the owner has rejected. Once the stale mitigation is removed, the biggest new risk in the PRD has no mitigation, and the accepted conflict with principle 1 ("Ra mắt nhanh… Tính năng không cần cho cổng của giai đoạn thì lùi sang giai đoạn sau") is not recorded anywhere in the PRD. The competitor row's mitigation "Ra P1 sớm" is also weakened by the much larger P1 and nothing says so.
- **Suggested fix:**
  - Rewrite the §11 mitigation, for example: "Phát hành cho gia đình một lần khi P1 đủ (quyết định của chủ sản phẩm, 25/11/2026); rủi ro chậm so với nguyên tắc 1 được chấp nhận. Giảm bằng: …". Add real mitigations, such as internal dogfooding on the owner's own device or a fixed checklist from the MM parity list.
  - Remove the `[ASSUMPTION]` tag and the §13 bullet, or replace the bullet with the accepted-risk statement.
  - Add one line under §1.1 principle 1 or §9.1: "P1 là ngoại lệ có chủ đích: ngang bằng Money Manager là điều kiện của SM-1."
  - Revisit the "Ra P1 sớm" mitigation in the competitor row.

---

## High

### H-1. Quỹ lost every way to move money between funds, and Quỹ balance is undefined
- **Location:** §3 glossary, Quỹ and Chuyển khoản nội bộ; FR-13; FR-14; §2.1 JTBD; UJ-2; UJ-3; addendum §11 ("Chuyển khoản bỏ `category_id`, `fund_id`").
- **Quote:** FR-13: "Một Giao dịch Thu hoặc Chi gắn tối đa một Quỹ …; Chuyển khoản nội bộ không gắn Quỹ (FR-14)." §3: "Quỹ — nhãn phân bổ tiền theo mục đích, độc lập với Tài khoản tiền". §2.1: "biết số dư thật của từng tài khoản và từng quỹ."
- **Problem:** Before this update a transfer could carry a Quỹ (the old FR-14 listed Quỹ for all three types). That was the only way to move money between Quỹ. Following Money Manager, which has no funds, removed that path without a replacement.
  - There is no way to reallocate, for example, 5 triệu from "Chi tiêu nhà" to "Du lịch", or to fund a Quỹ except by tagging Thu.
  - Nowhere does the PRD define how a Quỹ balance is computed (opening balance? Thu − Chi only?). Yet FR-13 shows a Quỹ riêng balance and §2.1 promises one per Quỹ.
  - The Quỹ of the transfer-fee Chi (FR-14) is also unspecified.
  - The Money Manager rule cannot settle this because MM has no Quỹ concept.
- **Impact:** Quỹ is a core differentiator. UX cannot design the fund screens and architecture cannot define the fund aggregates.
- **Suggested fix:** Add an FR, or a FR-13 bullet, that defines:
  - the Quỹ balance formula (initial allocation? Thu − Chi tagged to that Quỹ);
  - a separate "phân bổ lại giữa Quỹ" (reallocation between funds) operation that is not a Chuyển khoản nội bộ, does not touch Money accounts, and does not count as Thu/Chi, if the owner wants reallocation;
  - whether the transfer-fee Chi inherits a Quỹ or has none.
  Then update the §3 glossary, addendum §3 (`funds`, plus a possible `fund_allocations`), and the FR-13 privacy rules (a reallocation into or out of a Quỹ riêng).

### H-2. Multi-currency is now P1, but cross-currency transfers and conversions are undefined
- **Location:** FR-11; FR-14 (transfer fields); FR-10 (net worth); FR-9; FR-26; addendum §11 (`exchange_rate` per transaction).
- **Quote:** FR-14: "Chuyển khoản nội bộ là **một** bản ghi gồm: Tài khoản tiền nguồn, Tài khoản tiền đích, số tiền, phí…". FR-11: "Chủ hộ có thể … tạo Tài khoản tiền bằng Tiền tệ phụ".
- **Problem:** With sub-currency Money accounts in P1, a transfer from a VND account to a USD account needs two amounts, or an amount plus a rate. FR-14 has a single "số tiền" field and FR-11 says nothing about transfers. Other cases are also undefined:
  - Can a Thu/Chi in a sub-currency be posted to a VND account?
  - Is the fee in the source or the destination currency?
  - Which rate does net worth (FR-10) use: current or historical? FR-10 sums "Số dư mọi Tài khoản tiền", which are in different currencies.
  - How are budgets (FR-26) and the "Còn lại" totals (FR-25) converted?
- **Impact:** This is a P1 data-model decision (the shape of the transfer document) that the old "VND only in P1–P2" wording used to avoid.
- **Suggested fix:**
  - In FR-11/FR-14, define cross-currency transfers using Money Manager's behaviour (source amount, destination amount, implied rate), and say which currency the fee is in.
  - State which rate converts balances for net worth and the account-list totals.
  - Mark open points `[ASSUMPTION: kiểm tra trên máy đang dùng MM]` and add them to §13 and addendum §11.

### H-3. FR-9 and FR-53 disagree on when a card installment purchase counts as Chi
- **Location:** FR-9, bullets 2 and 4; FR-53, bullet 2; §13 FR-53.
- **Quote:** FR-9: "Khoản chi bằng thẻ là Chi tại thời điểm chi (vào báo cáo theo ngày chi), không phải lúc trả thẻ." FR-53: "Mỗi tháng app ghi một phần bằng tổng chia n … `[ASSUMPTION: cách ghi nhận vào báo cáo (chia đều n tháng thay vì ghi cả khoản vào tháng mua)…]`".
- **Problem:** FR-9 states unconditionally that a card spend is Chi on the purchase date. FR-53's default spreads an installment purchase over n months, card purchases included, which FR-53 names explicitly. The two rules also give different values for "dư nợ" (FR-9: everything spent on the card and not yet paid). Is the full principal outstanding from day 1, or only the parts generated so far? The architecture needs one recognition rule to design installment generation and the card statement maths.
- **Suggested fix:**
  - Add "trừ khoản Trả góp (FR-53)" to the FR-9 bullet.
  - In FR-9, say whether dư nợ includes the ungenerated installment balance.
  - Keep the MM check tag in one place (FR-53) and point FR-9 to it.

### H-4. FR-50 expenses and transfer fees have no Quỹ, so per-Quỹ reports cannot reconcile with total Chi
- **Location:** FR-50, bullets 1 and 4; FR-24 ("theo Quỹ"); FR-25 (Tổng kết); FR-26; UJ-3 ("xem báo cáo theo Danh mục và theo Quỹ").
- **Quote:** FR-50: "Giao dịch vẫn là một Chuyển khoản nội bộ: không có Danh mục, không gắn Quỹ". FR-24: "Thành viên có thể xem Thu, Chi, chênh lệch theo Kỳ, theo Danh mục, theo Quỹ…".
- **Problem:** FR-50 explains how these expenses appear in the by-Category report (as a separate line, under assumption) and in Ngân sách (excluded). It says nothing about the by-Quỹ report, and nothing about whether a Quỹ that pays insurance or savings ever shows that outflow. Total Chi in the by-Quỹ report will silently differ from total Chi in FR-24, FR-25 and FR-22. That hurts the UJ-3 reconciliation moment directly. The same gap applies to untagged Thu/Chi, but FR-50 makes it systematic for recurring large items such as insurance and savings.
- **Suggested fix:** In FR-24, add a "Không gắn Quỹ" row to the by-Quỹ report so it sums to total Chi, and say that FR-50 expenses and fees fall there unless H-1 gives them a Quỹ. State the same for the FR-25 Tổng kết view.

---

## Medium

### M-1. FR-27's paid "comparison by Category" overlaps the free category trend in FR-24
- **Location:** FR-24, bullet 2; FR-27; §5 table; §3 Ngân sách nâng cao.
- **Quote:** FR-24: "Chạm một Danh mục trong báo cáo để xem xu hướng của riêng Danh mục đó qua nhiều khoảng." FR-27: "Thành viên có thể so sánh chi tiết các Kỳ theo từng Danh mục và xuất báo cáo PDF".
- **Problem:** The free FR-24 drill-down already shows one Category across several periods, so the paid FR-27 feature "so sánh chi tiết các Kỳ theo từng Danh mục" has no defined difference. The boundary of the paywall is unclear for UX (P1 trend screen versus P3 upsell) and for §5. There is also a terminology mismatch: FR-24 uses "nhiều khoảng" (week/month/year/custom), while FR-27 and §5 say "Xu hướng nhiều Kỳ". Kỳ is a defined term (the household's monthly period), so the two are not the same thing.
- **Suggested fix:**
  - Define what FR-27 adds, for example a side-by-side table of every Category across N Kỳ with deltas and percentages, or the removal of FR-27's comparison bullet, leaving PDF and advanced budgets.
  - Replace "Xu hướng nhiều Kỳ" with "Xu hướng nhiều khoảng" in FR-27 and §5, or define the term once.

### M-2. FR-45 number input does not cover the decimal sub-currencies that are now in P1
- **Location:** FR-45, bullet 1.
- **Quote:** "Với tiền tệ không có phần thập phân (như VND), cả `.` và `,` đều là dấu phân cách hàng nghìn."
- **Problem:** The rule was written when P1–P2 used VND only. P1 now allows USD and EUR accounts (FR-11), but the PRD does not say how "1,50" or "1.500" is parsed for a currency with decimals in each UI language, how amounts are displayed, or how the FR-16 calculator handles decimals. Addendum §3 stores minor units, so the rule determines the stored value.
- **Suggested fix:** Add a bullet for currencies with decimals: the decimal separator follows the UI language, the number of digits follows the currency, and the parsed value is always shown before saving. Add it to §13.

### M-3. The FR-56 reminder contradicts itself on web and conflicts with the server principle
- **Location:** FR-56, bullets 1 and 3; FR-21; NFR-3; addendum §1 ("Cloud Functions chỉ nhận webhook"); addendum §10 and §11.
- **Quote:** FR-56: "Nhắc là thông báo trên thiết bị, chạy cả khi mất mạng". Addendum §10: "trên bản web nhắc phải đi qua Web Push từ máy chủ … Cần kiến trúc chốt có làm nhắc cho bản web ở P1 hay không."
- **Problem:**
  - On web, the reminder can only be a scheduled server push. That breaks the "chạy cả khi mất mạng" promise and the per-device local setting.
  - A server push also adds a scheduled server job, which contradicts addendum §1 ("chỉ nhận webhook") without being flagged as an exception the way the AI exception in §8 is.
  - The P1 user who needs this most (Lan, iPhone web, SM-1) may get nothing, and the PRD leaves that open.
- **Suggested fix:**
  - Decide in the PRD whether the web reminder is in P1.
  - If it is, scope "chạy cả khi mất mạng" to the Android app and add the server-push exception to addendum §1/§2 next to the AI exception.
  - If it is not, say so in FR-56 and NFR-3, and add a §11 risk note for SM-1.

### M-4. The FR-13 surface list misses new P1 surfaces, and editing another member's Quỹ riêng tag is undefined
- **Location:** FR-13, "Quy tắc áp cho mọi nơi dữ liệu đi ra"; FR-7 (account detail); FR-17 (upcoming list, generation); FR-53; FR-14/FR-52 (editing Quỹ).
- **Quote:** FR-13: "Quy tắc áp cho mọi nơi dữ liệu đi ra: Lịch sử sửa (FR-15), báo cáo kể cả xu hướng (FR-24, FR-27), xem sổ, tìm kiếm và lọc (FR-25), sao chép và sửa hàng loạt (FR-51, FR-52), widget (FR-22), file xuất…". FR-52: "Chỉ gắn được Quỹ chung hoặc Quỹ riêng của chính người sửa (FR-13)."
- **Problem:**
  - The list omits the FR-7 per-account detail by day/month/year, the FR-17 list of upcoming occurrences (visible to every member), and the FR-53 installment display.
  - FR-17/FR-53 generation runs on any writer's device (FR-17 bullet 5). That device must write a `fund_id` for a Quỹ riêng it cannot read. This is an architecture constraint that should be stated.
  - FR-14 and FR-52 do not say whether a member may remove or replace another member's Quỹ riêng tag on a visible transaction. Doing so silently changes that person's private balance.
- **Suggested fix:**
  - Add FR-7 detail, the FR-17 upcoming list and FR-53 to the FR-13 list.
  - Add a FR-13 bullet: "Chỉ chủ Quỹ đổi hoặc bỏ được Quỹ riêng đã gắn trên Giao dịch; Thành viên khác sửa được các trường còn lại", or the opposite, as an assumption.
  - Note in FR-17 that recurrences tagged to a Quỹ riêng keep the opaque fund ID.

### M-5. Addendum §4 private-fund surface list was not updated
- **Location:** addendum §4, "Các bề mặt phải kín".
- **Quote:** the list ends at "dữ liệu gửi Trợ lý AI; thông báo đẩy."
- **Problem:** The PRD FR-13 list now includes widget (FR-22), copy and batch edit (FR-51, FR-52), Excel export (FR-31), Excel import (FR-57) and reminders (FR-56). The addendum, which is the architect's input, does not include them, nor the items in M-4. Excel files are generated on the device (addendum §11), so the masking must happen in client-visible data. This affects the data-model hint "tách tên và số dư Quỹ riêng ra document riêng".
- **Suggested fix:** Add the missing surfaces to addendum §4: widget, copy, batch edit, Excel export and import on the device, local reminders, recurrence and installment generation, account detail, and the upcoming list.

### M-6. Addendum data model and §5 lack the new P1 entities and report loads
- **Location:** addendum §3 (base collections), §5 ("Báo cáo trên NoSQL", "Loại Tài khoản tiền mới"), §11 technical notes.
- **Quote:** §3: "`users`, `households` …, `transactions` (…), `inbox`, `monthly_summaries/{yyyy-mm}`". §5: "báo cáo theo Kỳ tuỳ chỉnh, theo Người tạo (FR-24), theo Dòng tách (FR-18), Báo cáo nâng cao (FR-27) khó làm…".
- **Problem:** §11 adds `account_groups` and `day_notes`, but no hint covers these P1 entities:
  - `budgets` (FR-26, now P1);
  - an installment parent record (FR-53 refers to `installment_id`, but no collection holds n, the total or the remaining amount);
  - recurrence rules with every-N and show-on-date versus from-the-1st (FR-17);
  - sub-currencies and current rates (FR-11);
  - templates (FR-16), the note-suggestion store (FR-16) and per-user/device reminder settings (FR-56);
  - "khoản đi mượn" in the §5 type list (only `receivable` is listed, while FR-10 lists "cho mượn/đi mượn").
  §5's report-risk paragraph also omits the new P1 load: multi-period trend (FR-24), weekly periods with week start (FR-23), FR-50 recompute, carry-over (FR-54), currency conversion, net-worth trend (FR-10) and account detail (FR-7). PRD §11 already lists some of these.
- **Suggested fix:** Extend the addendum §11 "Ghi chú kỹ thuật" bullets, or §3 "Trường cần thêm", with these entities. Update the §5 report paragraph and the `monthly_summaries` note to cover week periods, FR-50, FR-54 and currency.

### M-7. JSON export with localized column names breaks the FR-49 restore; Excel round-trip is undefined
- **Location:** FR-31, export bullet 1; FR-43; FR-49; FR-57.
- **Quote:** FR-31: "File xuất ở mọi định dạng (Excel, CSV, JSON) dùng tên cột theo Ngôn ngữ giao diện (FR-43)".
- **Problem:** The old text applied this to "File xuất" in general. "mọi định dạng" now explicitly includes JSON, whose keys would change with the UI language. FR-49 restores from JSON across devices and users, and addendum §5 expects a stable `schema_version` format. The PRD also does not say whether an FR-31 Excel export can be re-imported through FR-57; Money Manager's export and import templates round-trip.
- **Suggested fix:** Limit localized headers to Excel and CSV; JSON keys stay fixed and language-neutral. Add one line on whether the FR-31 Excel export matches the FR-57 template.

### M-8. Removing an account hides its transfers, which silently changes other accounts' balances
- **Location:** FR-7 bullet "Xoá và khôi phục"; §13 FR-7.
- **Quote:** "`[ASSUMPTION: như Money Manager, Giao dịch của Tài khoản tiền đã xoá không hiện trong sổ và báo cáo cho tới khi khôi phục…]`"
- **Problem:** A transfer between a deleted account and a live one, including a credit-card payment from a billing account (FR-9), would disappear. The live account's Số dư would then change, which contradicts §3 ("Số dư … luôn được tính") and the UJ-3 reconciliation. The deletion warning counts only "số Giao dịch bị ảnh hưởng" of the deleted account.
- **Suggested fix:** State how transfers involving a deleted account are treated: kept on the live side, or hidden with a warning that names the affected live accounts. Add this to the MM check list in §11.

---

## Low

### L-1. Phase-label convention is overloaded and incomplete
- **Location:** §0 "Cách đọc"; headings of FR-11 and FR-26 ("— Miễn phí"); §4.10, §4.13, §4.15 headings.
- **Quote:** §0: "FR không ghi giai đoạn thuộc P1. FR ghi `— P2` hoặc `— P3` ra mắt ở giai đoạn đó."
- **Problem:**
  - FR-11 and FR-26 put a pricing tag in the heading slot that §0 reserves for a phase. Tooling or readers parsing "— X" may misread them.
  - FR-32, FR-37…FR-42 and FR-48 carry no label of their own and are P2/P3 only because of the section heading, which §0's rule does not mention. A literal reading makes them P1.
- **Suggested fix:**
  - Move "Miễn phí" into the body, or say in §0 that "— Miễn phí" is a pricing tag.
  - Add to §0: "Nhãn giai đoạn ở tiêu đề mục §4.x áp cho mọi FR trong mục."

### L-2. "No Category/Fund on transfers" is not carried into related FRs
- **Location:** FR-16 (Mẫu giao dịch), FR-18 (Dòng tách), FR-37/FR-41 (AI suggestions), FR-57 (template columns).
- **Quote:** FR-18: "tách một Giao dịch thành nhiều Dòng tách, mỗi dòng một Danh mục và Quỹ." FR-57: columns "…phí, Danh mục, Danh mục con, Quỹ…".
- **Problem:** None of these FRs says that transfers cannot be split, that transfer templates and AI-proposed transfers have no Category or Quỹ, or that FR-57 rejects (or ignores) Category or Quỹ on transfer rows. This is implied but invites inconsistent stories.
- **Suggested fix:** Add one clause to each of FR-16, FR-18, FR-41 and FR-57, or one line in FR-14 that applies everywhere.

### L-3. FR-23 recomputes current-period reports immediately but keeps the current budget
- **Location:** FR-23, bullets 2 and 3; FR-26.
- **Quote:** "Đổi ngày bắt đầu Kỳ thì báo cáo các Kỳ cũ được tính lại…" / "Ngân sách của Kỳ hiện tại giữ nguyên tới hết Kỳ."
- **Problem:** Now that FR-26 is in P1, the budget-versus-actual chart for the current Kỳ would compare a budget on the old period boundaries with actuals on the new ones.
- **Suggested fix:** State that the period change takes effect from the next Kỳ for both reports and budgets, or define which window the budget chart uses during the current Kỳ.

### L-4. CR-3 promises export of a User's data, but FR-31 lets only Chủ hộ export
- **Location:** CR-3; FR-31, first sentence.
- **Quote:** CR-3: "Xuất và xoá toàn bộ dữ liệu của Người dùng hoặc cả Hộ (FR-31)." FR-31: "Chủ hộ có thể xuất toàn bộ dữ liệu Hộ…".
- **Problem:** A Người ghi cannot export their own data. Excel export is now a basic Money Manager feature, and in Money Manager any user can export, so the MM rule points the other way too.
- **Suggested fix:** Let every Member export what they can see (with FR-13 masking applied), or state that a non-owner's export right is limited and why.

### L-5. "Carry-over" names two different features
- **Location:** §3 Ngân sách nâng cao; FR-26 bullet 2; FR-27; FR-54.
- **Quote:** §3: "chuyển phần dư hoặc phần vượt sang Kỳ sau" (paid, P3). FR-54: "Chuyển số dư sang Kỳ sau (Carry-over)" (free, P1).
- **Problem:** Two features with near-identical Vietnamese names and different pricing and phase invite UX and story confusion.
- **Suggested fix:** Rename one, for example "Chuyển Ngân sách dư/vượt" for the FR-27 budget rollover, and add a "khác với FR-54" note.

### L-6. Whether FR-50 counts in "Còn lại" is not stated for FR-22 and FR-54
- **Location:** FR-22 ("Widget tổng: Thu, Chi, Còn lại"); FR-54 ("số Còn lại (Thu − Chi)").
- **Problem:** FR-25 states that its totals include the FR-50 exception. FR-22 and FR-54 compute the same figures without saying so, which could produce three different "Còn lại" values on screen.
- **Suggested fix:** In FR-22 and FR-54, add "cùng quy tắc tổng của FR-25 (gồm ngoại lệ FR-50)".

### L-7. FR-25 "Tháng" view and weekly view versus Kỳ are ambiguous
- **Location:** FR-25 views; FR-24 ("tháng (theo Kỳ)").
- **Quote:** FR-25: "**Tháng** — tổng … của từng tháng trong năm"; "**Tuần** — … từng tuần trong Kỳ".
- **Problem:** The PRD does not say whether "tháng" is a calendar month or a Kỳ, as FR-24 defines it, or how weeks that straddle a Kỳ boundary are treated.
- **Suggested fix:** Say "từng Kỳ trong năm" if that is meant, and define straddling weeks (or mark it for the MM check).

### L-8. Success metrics do not trace to the parity scope that now justifies P1
- **Location:** §10 SM-1, SM-6; §9.1 "Ngang bằng Money Manager".
- **Quote:** SM-1: "Validates FR-14, FR-20, FR-21, FR-30."
- **Problem:** §9.1 justifies the whole parity set by SM-1, yet SM-1's trace list names none of those FRs (FR-9, FR-17, FR-50, FR-53, FR-57 and others). SM-6 (speed of entry) does not cover the FR-22 quick-add widget. No counter-metric watches whether the added fields (fee, rate, installments) slow the entry flow, which principle 5 "Đơn giản" protects. The metrics remain valid, so this is traceability only.
- **Suggested fix:** Add "và các FR ngang bằng Money Manager ở §9.1" to SM-1, add FR-22 to SM-6, and optionally note that SM-6 also acts as the counter-metric for P1 form complexity.

### L-9. Principle 4 lists what Gói may limit and omits paid reports
- **Location:** §1.1 principle 4; §5 table, FR-27 row.
- **Quote:** "Gói chỉ giới hạn số người, số Quỹ chung, dung lượng ảnh, Lượt AI và quảng cáo (§5)".
- **Problem:** §5 and FR-27 also put advanced reports, PDF and advanced budgets behind Gói. The word "chỉ" makes this a contradiction. The issue predates this update, but it is newly visible because this update re-scoped FR-27.
- **Suggested fix:** Add "và Báo cáo nâng cao (FR-27)" to the list in principle 4, or rephrase it as "không bao giờ giới hạn đồng bộ hay tính năng ghi chép cơ bản".
