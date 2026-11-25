---
title: OurMoney — Accessibility review of the UX spines
reviewed: 2026-11-25
lens: Accessibility (WCAG 2.2 AA + Android / Material and iOS-Safari PWA norms)
inputs:
  - DESIGN.md (updated 2026-11-25, colour theme A)
  - EXPERIENCE.md (updated 2026-11-25)
  - .memlog.md (colour theme A decisions, last entries)
  - ../../prds/prd-our-money-management-2026-11-24/prd.md (NFR-11, FR-2, FR-25)
status: findings only — spines not edited
---

# Accessibility review — DESIGN.md + EXPERIENCE.md

## Summary

| Severity | Count |
|---|---|
| Critical | 0 |
| High | 9 |
| Medium | 14 |
| Low | 10 |
| **Total** | **33** |

Severity is by user impact: **High** = a user group (screen reader, low vision, large text, keyboard-only, colour-blind) cannot complete or reliably understand a P1 core flow (record, Book, reports, desktop reconciliation) as specified; **Medium** = real barrier on a secondary path, or a gap the build will likely get wrong without a spine rule; **Low** = polish, or already mostly covered.

The spines already do much right: colour-never-alone rule, sign + U+2212 on amounts, text on Pending sync pill, lock + text on Private fund, keypad key labels, row-as-one-sentence, chart text alternative, reduced-motion statement, 48 dp intent, no swipe-to-change-Period. Most findings are about **unspecified** behaviour where Flutter defaults will not meet the bar on their own.

## Contrast verification (recomputed)

All ratios in `DESIGN.md › Độ tương phản` were recomputed from the frontmatter hex values with the WCAG 2.x relative-luminance formula and **match to 2 decimals** (light and dark). Accepted limits — light `{colors.income}` icons 2.54 / 2.07, `{colors.expense}` on `surface-container-high` 2.99, `{colors.pending}` inside the pill 2.86 — are recorded with a mitigation (sign / shape / text). Those are **not** re-flagged here.

Additional pairs computed for this review (not in the spine table):

| Pair | Light | Dark | Note |
|---|---|---|---|
| Selected segment fill vs track (`surface-container-lowest` vs `surface-container`) | 1.16 | 1.20 | see A11Y-02 |
| Selected text vs unselected text (`primary` vs `on-surface-variant`) | 1.71 | **1.01** | see A11Y-02 |
| `income-text` vs `expense-text` (to each other) | 1.15 | — | near-identical luminance; in greyscale / red-green CVD only the sign separates them (A11Y-06) |
| Focus ring in `primary` around `filter-chip-active` / active sidebar item (`primary-container` = `primary`, O-4) | **1.00** | 4.99 | see A11Y-01 |
| `amount-input` block vs `surface` | 1.05 | 1.08 (chip vs surface) | field boundary, see L-02 |
| `keypad-key-operator` `primary` on `surface-container-high` | 4.46 | 5.88 | 20px bold = large text, passes 3:1 |
| `outline` meta on `surface-container-low` | 4.08 | 5.22 | fails 4.5 if meta ever sits on a tinted tile (L-01) |
| `outline` meta on white card | 4.502 | 4.96 | passes by 0.002 — no headroom (L-01) |
| `on-primary-container` on `primary-container` | 4.555 | 7.78 | passes, thin margin |

---

## High

### A11Y-01 — No focus indicator is defined
- **Severity:** High
- **Location:** DESIGN.md › Components (no focus state on any component, no focus token); EXPERIENCE.md › Accessibility Floor ("có vòng tiêu điểm thấy được" only).
- **Problem:** Desktop web (UJ-3 reconciliation) and Android with a hardware keyboard / switch access need a visible focus ring. No colour, width, offset or shape is specified. Default Flutter focus highlights are faint on `surface` tints, and a `{colors.primary}` ring around `filter-chip-active` / active `sidebar-nav` item is 1.00:1 because `primary-container` = `primary` (O-4).
- **WCAG:** 2.4.7 Focus Visible (AA); 1.4.11 Non-text Contrast (AA) for the indicator; 2.4.13 Focus Appearance (AAA, as target).
- **Suggested spine fix:** Add a `focus-ring` entry in DESIGN.md: 2px solid ring + 2px offset in `{colors.on-surface}` (light 16.3:1 on surface) / `{colors.on-surface-dark}`, or a two-tone ring (inner `{colors.surface}`, outer `{colors.primary}`) so it reads on `primary-container`. State in Components that every interactive component (rows, table rows, chips, keypad keys, segments, nav items, step buttons) shows it on keyboard focus.

### A11Y-02 — Selected state of view-switcher, segmented-tabs and bottom-nav is colour-only, and the colours barely differ
- **Severity:** High
- **Location:** DESIGN.md › `view-switcher`, `segmented-tabs`, `bottom-nav` (frontmatter + Components).
- **Problem:** Selected segment = white fill on `surface-container` track (1.16:1 light, 1.20:1 dark) + text in `primary` instead of `on-surface-variant` (1.71:1 light, **1.01:1 dark**). Bottom-nav active = `primary` + bold vs `on-surface-variant` (1.01:1 in dark). Low-vision and colour-blind users cannot tell which Book view (Ngày / Lịch / Tuần / …) or Reports breakdown (Danh mục / Tài khoản tiền / Quỹ / Người tạo) is active — both inside the NFR-11 reports flow.
- **WCAG:** 1.4.1 Use of Color (A); 1.4.11 Non-text Contrast (AA) for state indicators.
- **Suggested spine fix:** Give selected segments a non-colour cue with ≥ 3:1 against the track: e.g. selected fill `{colors.primary}` + `{colors.on-primary}` text (as `type-selector` already does), or a 2px `{colors.on-surface}` underline / border plus bold weight. Bottom-nav: M3 active-indicator pill behind the icon + filled icon variant for the active tab. Add the pair to the contrast table for both modes.

### A11Y-03 — S11 record form has no defined layout at 200% text
- **Severity:** High
- **Location:** EXPERIENCE.md › Accessibility Floor (first bullet), Component Patterns › S11 / `keypad-key`; DESIGN.md › `keypad-key` (`height: 48px` fixed), `amount-input`, `button-primary` Save variant, Typography › Co giãn chữ.
- **Problem:** At 200% on a 390 dp phone the form stacks: `type-selector` + `amount-input` (expression 28→56px, result 20→40px) + 4×4 keypad (digits 18→36px in fixed 48px keys — clips) + sticky Save bar ("Lưu · 392.000 ₫" at 18→36px) + Category / Account / Date / Note. The keypad and sticky bar alone can fill the viewport, leaving fields unreachable, and fixed `height: 48px` keys clip their glyph. The spine only says the Save bar stays sticky and labels wrap. NFR-11 makes this flow a hard requirement.
- **WCAG:** 1.4.4 Resize Text (AA); 1.4.10 Reflow (AA, web); NFR-11.
- **Suggested spine fix:** In Accessibility Floor, specify S11 at 200%: keypad keys use `minHeight: 48px` (not fixed height) and may cap glyph scaling at ~1.5× while keeping semantics; the whole form above the sticky bar scrolls; keypad can collapse (chevron) to reveal fields; Save bar may drop the amount from the label at ≥ 175% and keep it in the semantics label; the expression wraps / scrolls horizontally, the result line never truncates. Add a Stitch/mock frame for S11 at 200% before build.

### A11Y-04 — Amount announcements are only specified for transaction rows; sign, currency and locale reading are not defined
- **Severity:** High
- **Location:** EXPERIENCE.md › Accessibility Floor (row sentence), Voice and Tone › Định dạng số tiền, Câu hỏi mở UX-Q3; DESIGN.md › Typography › Số tiền, O-7.
- **Problem:** Text-to-speech engines read U+2212 "−" inconsistently (often silently), read "₫" as nothing or "dong sign", and an English TTS reads `392.000 ₫` as "three hundred ninety-two point zero zero zero". Only `transaction-row` has a defined spoken form. Not covered: summary cards (Thu / Chi / Còn lại), day-group subtotals, account balances (including negative credit-card / loan balances, O-7), amount-input result line, Save button label, `book-table` amount cells, Budget figures, widget totals, transfers with fee, foreign-currency amounts with "≈ X ₫". The UX-Q3 temporary rule (a negative Expense shown as `+25.000 ₫` in income colour inside an Expense category) will be announced as income unless the spoken label says "hoàn tiền / Chi âm".
- **WCAG:** 1.3.1 Info and Relationships (A); 4.1.2 Name, Role, Value (A); 3.1.2 Language of Parts (AA).
- **Suggested spine fix:** Add an "Đọc số tiền" rule to Accessibility Floor: every amount gets an explicit semantics label built from the value, never from the rendered glyphs — type word + magnitude + currency name in the UI language, e.g. "Chi 392.000 đồng", "Thu 5 triệu đồng", "Chuyển khoản 2.000.000 đồng, Techcombank sang MoMo, phí 3.300 đồng", "Còn lại âm 1.200.000 đồng", "Dư nợ 4.500.000 đồng", "Hoàn tiền 25.000 đồng, Ăn uống". Pass the UI locale to the semantics so the correct TTS voice is used. Resolve UX-Q3 with the spoken form included.

### A11Y-05 — Flutter web (PWA) platform gaps: semantics tree and system text size
- **Severity:** High
- **Location:** EXPERIENCE.md › Responsive & Platform (Web điện thoại, Web máy tính), Accessibility Floor; PRD NFR-11.
- **Problem:** Lan, a primary recorder in UJ-2, uses the iPhone PWA. Flutter web does not build its accessibility DOM until semantics are enabled (by default VoiceOver users must first find a hidden "Enable accessibility" control). iOS Safari does not pass the system Dynamic Type size to web content, so "cỡ chữ hệ thống tới 200%" cannot be met on iPhone web through the OS setting alone. Canvas rendering also ignores forced-colours / high-contrast modes on desktop. The spine claims feature parity for web phone without saying how NFR-11 is met there.
- **WCAG:** 4.1.2 Name, Role, Value (A); 1.4.4 Resize Text (AA); NFR-11.
- **Suggested spine fix:** Add a "Khả năng tiếp cận trên bản web" row to Responsive & Platform: semantics enabled at startup on web (no opt-in step); text scaling on web comes from browser zoom (Safari aA page zoom, Ctrl/Cmd +) up to 200%, and the layout must reflow at 320 CSS px; add an in-app "Cỡ chữ" setting in Settings › Hiển thị (100–200%) as the guaranteed path on iPhone web. Mark the forced-colours limitation as a known limit. Flag to architecture as a platform constraint.

### A11Y-06 — Colour is the only cue on several totals, and income vs expense text colours have near-equal luminance
- **Severity:** High
- **Location:** DESIGN.md › `day-group-header` (subtotals in `income-text` / `expense-text`, no sign or label stated), `summary-card` tiles; EXPERIENCE.md › HV-8 (Lịch / Tuần / Tháng: "Thu, Chi, Còn lại từng ngày"), `account-card` negative balance (O-7), Còn lại / Net figure in `primary`.
- **Problem:** The colour-never-alone rule is stated for transaction rows, but day-group subtotals, calendar day cells, week / month rows, the "Còn lại" figure when negative, and negative balances have no sign or label specified. `income-text` vs `expense-text` is 1.15:1 luminance — for red-green colour blindness or greyscale they look the same. Money Manager's calendar convention (two coloured numbers per cell, no labels) is exactly what would be copied.
- **WCAG:** 1.4.1 Use of Color (A).
- **Suggested spine fix:** Extend the "Không chỉ dùng màu" bullet to all totals: every income total carries `+` and every expense total `−` (or a "Thu"/"Chi" label / icon); in Calendar cells use fixed positions (Thu top, Chi below) plus sign; Còn lại uses `−` when negative; negative balances show `−` (resolve O-7 with sign, not colour). Add a component note in DESIGN.md `day-group-header` and the future calendar cell.

### A11Y-07 — Calendar, Week and Month views have no screen-reader or large-text specification
- **Severity:** High
- **Location:** EXPERIENCE.md › HV-8, Component Patterns › `view-switcher`; DESIGN.md (no calendar component).
- **Problem:** A 7-column month grid on a 390 dp phone gives ~50 dp per cell; three amounts per day ("Thu, Chi, Còn lại") cannot fit at 100%, let alone 200%. Spoken form of a day cell (date, weekday, totals, day-note dot) is not defined, nor how a screen reader moves through the grid or what "chạm ngày → Ngày" announces. The day-note dot `[ASSUMPTION]` is a colour/shape-only marker. Book views are part of UJ-2 and the Calendar can be the user's start screen (I).
- **WCAG:** 1.3.1 (A); 1.4.4 (AA); 1.4.10 (AA, web); 2.4.6 Headings and Labels (AA); 4.1.2 (A).
- **Suggested spine fix:** Add a calendar-cell rule: each cell is one focusable item labelled "Thứ Ba, 24 tháng 11: Thu 5.000.000 đồng, Chi 392.000 đồng, có ghi chú"; days without transactions are still focusable with "không có Giao dịch"; cells show at most one figure (e.g. Chi, with sign) when text scale > 130%, or the view falls back to a week-list layout; the day-note dot has a semantics label. Week/Month rows read as "Tuần 3, 16–22/11: Thu …, Chi …, Còn lại …".

### A11Y-08 — Save feedback and focus return after S11 closes are not specified
- **Severity:** High
- **Location:** EXPERIENCE.md › State Patterns ("Offline, đang ghi": button becomes "Đã lưu trên máy này" then the form closes), Key Flow UJ-2 steps 5–6, Interaction › Desktop (Esc closes form, dialog/side panel).
- **Problem:** The confirmation lives in the button that is about to disappear; a screen-reader user hears nothing or a truncated message, and focus lands at an undefined place (often the top of Home). Same for dialogs, the desktop side panel, bottom sheets and S12 delete. This is the core record flow named in NFR-11.
- **WCAG:** 4.1.3 Status Messages (AA); 2.4.3 Focus Order (A); 3.2.1/3.2.2 predictability.
- **Suggested spine fix:** Add to Accessibility Floor: on Save, announce a polite status "Đã lưu Chi 392.000 đồng trên máy này, chờ đồng bộ" (or "đã lưu" online); return focus to the control that opened S11 (FAB, Template chip, quick-record button, table row / "Giao dịch mới" button); on desktop, focus the newly added table row. Every dialog / sheet / side panel traps focus while open and returns it to its opener on close.

### A11Y-09 — No keyboard model for the desktop Book table, filters and batch selection
- **Severity:** High
- **Location:** EXPERIENCE.md › S14, Interaction › Chọn nhiều, Lọc và tìm, Desktop; DESIGN.md › `book-table`, `filter-chip`.
- **Problem:** "Desktop dùng được hoàn toàn bằng bàn phím" is stated, but not how: a table of hundreds of rows with a checkbox column becomes 2+ tab stops per row; how a row opens S12 (Enter? a link in the Category cell?); how filter chips open their multi-select menus and close (Esc); how "Chọn tất cả kết quả" relates to the header checkbox; where focus goes when the batch action bar appears; no bypass for the 8 sidebar items + switcher + filter row before the table. UJ-3 is the desktop key flow.
- **WCAG:** 2.1.1 Keyboard (A); 2.4.1 Bypass Blocks (A); 2.4.3 Focus Order (A); 1.3.1 (A) for table header / cell relationships.
- **Suggested spine fix:** Add a "Bàn phím trên desktop" block: book-table exposed as a data table with column headers; rows use roving focus (one Tab stop into the table, ↑/↓ between rows, Space toggles the row checkbox, Enter opens S12); header checkbox selects visible rows and announces "Đã chọn N"; when ≥ 1 row is selected, the action bar is reachable with one Tab / a shortcut and announces its count; filter chips are menu buttons (Enter/Space opens, arrows move, Esc closes and returns focus to the chip); a "Bỏ qua tới bảng Giao dịch" skip link / landmark order: sidebar, filters, summary cards, table.

---

## Medium

### M-01 — Amount expression errors: message, cases and announcement undefined
- **Location:** EXPERIENCE.md › Interaction › Ô số tiền; Component Patterns › `button-primary` ("Tắt khi chưa hợp lệ, có dòng lý do bên dưới").
- **Problem:** Only "biểu thức bắt đầu bằng + × ÷ không hợp lệ: dòng kết quả báo lỗi" is specified. Undefined: the error text, trailing operator (`350000+`), division by zero, double operators, result over the maximum amount, empty amount on Save, how the error is shown (colour `{colors.error}` alone?), whether the Save-disabled reason is linked to the button for screen readers.
- **WCAG:** 3.3.1 Error Identification (A); 3.3.3 Error Suggestion (AA); 1.4.1 (A); 4.1.3 (AA).
- **Suggested spine fix:** Table of expression states with exact Vietnamese/English copy (e.g. "Chưa đủ phép tính — xoá dấu + ở cuối", "Không chia cho 0", "Số tiền vượt giới hạn"); error = error icon + text in `{colors.error}`; the result line is a polite live region announced after a short pause (not every keystroke); disabled Save exposes its reason as its semantics hint.

### M-02 — Touch targets below the spine's own 48 dp floor
- **Location:** DESIGN.md › `quick-record-button` (`minHeight: 44px`), `household-switcher` (`minHeight: 44px`), `filter-chip` (6px padding + 14px line ≈ 26px tall, ✕ inside), `toggle-switch` (28px tall), `period-selector` step buttons 32/36px (`[ASSUMPTION]` hit area), `view-switcher` (height unspecified), checkbox in `book-table` (size unspecified); EXPERIENCE.md › Accessibility Floor (≥ 48 dp incl. chips).
- **Problem:** DESIGN and EXPERIENCE disagree; 44px meets WCAG 2.5.8 (24px) but not the Android 48 dp norm the spine adopts. The chip's clear ✕ is a second small target inside the chip.
- **WCAG:** 2.5.8 Target Size (Minimum) (AA); Android / Material 48 dp guideline.
- **Suggested spine fix:** Add `minTouchTarget: 48px` to every interactive component in DESIGN.md (visual size may stay smaller, hit area expands); change `quick-record-button` and `household-switcher` to 48px; make the chip's ✕ a separate 48 dp target or make "tap active chip → clear" the action; desktop checkboxes ≥ 24×24 CSS px hit area.

### M-03 — Gesture-only interactions without alternatives
- **Location:** EXPERIENCE.md › Interaction › Chọn nhiều (long-press is the only way into multi-select on mobile), HV-15 / Categories (drag-to-reorder `[ASSUMPTION]`), HV-12 (swipe between photos).
- **Problem:** Long-press is not discoverable and needs a TalkBack custom action; drag reorder has no single-pointer alternative; photo swipe is a path-based gesture.
- **WCAG:** 2.5.7 Dragging Movements (AA); 2.5.1 Pointer Gestures (A); 4.1.2 (A).
- **Suggested spine fix:** Add a visible "Chọn" action in the Book app bar (overflow) and a semantics custom action "Chọn nhiều" on each row; reorder via "Di chuyển lên / xuống" buttons or a move menu in sort mode; photo viewer has prev/next buttons and a "ảnh 2 trên 5" label.

### M-04 — Sticky and translucent elements can hide the focused item
- **Location:** DESIGN.md › `book-table` (`amountSticky: right`), `top-app-bar` / `bottom-nav` (fixed, blurred); EXPERIENCE.md › S11 sticky Save bar.
- **Problem:** Tabbing through table cells scrolled horizontally puts focused cells under the sticky Amount column; on mobile web with a hardware keyboard, focused Note / Date fields can sit under the sticky Save bar or bottom-nav.
- **WCAG:** 2.4.11 Focus Not Obscured (Minimum) (AA, new in 2.2).
- **Suggested spine fix:** State that focus changes scroll the focused element fully clear of sticky regions (scroll padding = sticky size); with row-level focus (A11Y-09) the table focuses whole rows, not cells.

### M-05 — Form labels and the amount field's input model are not specified
- **Location:** EXPERIENCE.md › S11 field order; DESIGN.md › `amount-input` (no visible label — only the currency symbol), chips "Ảnh" / "Tag".
- **Problem:** No rule for persistent visible labels on Category / Account / Date / Note (placeholder-only fields are likely from Stitch mocks). The amount field is a custom keypad-driven field: its accessible name ("Số tiền, Chi"), its value (expression + result), and behaviour with a hardware keyboard on phone / tablet, or with the system keyboard suppressed, are undefined.
- **WCAG:** 3.3.2 Labels or Instructions (A); 1.3.1 (A); 2.5.3 Label in Name (A); 4.1.2 (A).
- **Suggested spine fix:** Rule: every field has a persistent visible label (not placeholder only); the amount field announces "Số tiền, [loại], [biểu thức], bằng [kết quả]"; accepts hardware-keyboard digits and operators on all platforms; does not open the system keyboard on touch (web: `inputmode="none"` equivalent) but remains an editable text field for assistive tech.

### M-06 — App lock timeout can discard in-progress entry; PIN pad accessibility unspecified
- **Location:** EXPERIENCE.md › State › App bị khoá, S6; PRD FR-2 ("chọn sau bao lâu không dùng thì app hỏi lại").
- **Problem:** Not stated whether an S11 draft survives the lock; slow typists, switch-access and screen-reader users are the ones who hit the timeout mid-entry. PIN pad semantics (no digit echo, "đã nhập 3 trên 6"), wrong-PIN error and the WebAuthn fallback on web are undefined; a custom PIN pad blocks password managers / paste.
- **WCAG:** 2.2.1 Timing Adjustable (A — user-chosen timeout helps if a long / "chỉ khi rời app" option exists); 3.3.1 (A); 3.3.8 Accessible Authentication (Minimum) (AA).
- **Suggested spine fix:** Lock preserves the open form and returns to it after unlock; timeout options include a long value and "chỉ khi chuyển app"; PIN pad keys labelled, entered digits announced as count only, wrong PIN announced as text; "Quên PIN → đăng nhập lại" is documented as the non-memory alternative (3.3.8), and on web the PIN field accepts paste / password-manager fill.

### M-07 — Sync conflicts and server rejections are not surfaced to the user
- **Location:** EXPERIENCE.md › State › Xung đột sửa offline ("Không có hộp thoại"), Lỗi lưu / máy chủ từ chối; Key Flow UJ-2 exception.
- **Problem:** A user's edit can be silently overruled (only visible deep in S12 › Lịch sử sửa). Rejections appear on the row, but nothing tells a screen-reader user (or anyone not scrolled there) that a row failed.
- **WCAG:** 3.3.1 Error Identification (A); 4.1.3 Status Messages (AA).
- **Suggested spine fix:** Non-blocking notice on the affected row ("Bản sửa của bạn không được giữ — xem Lịch sử sửa") and a Home line "N thay đổi cần xem lại" (role status, link to filtered list); rejections announced once as a polite status with the reason and recovery action.

### M-08 — Status messages beyond Save are not defined
- **Location:** EXPERIENCE.md › Dải trạng thái offline; "Totals for this filter" ("N Giao dịch khớp"); Thanh hành động chọn nhiều (count); "N Giao dịch chờ đồng bộ" (`role="status"`).
- **Problem:** Offline / online transitions, filter result counts, batch selection counts and import progress change silently for screen-reader users; conversely a status region on the pending count can re-announce on every sync tick.
- **WCAG:** 4.1.3 Status Messages (AA).
- **Suggested spine fix:** Specify: offline banner announced once when connectivity changes ("Mất mạng — vẫn ghi được, sẽ đồng bộ sau" / "Đã có mạng"); filter results announce "N Giao dịch khớp" after the filter settles; selection bar announces "Đã chọn N"; pending count announced only when it reaches 0 or changes after a save, not continuously.

### M-09 — O-2 toggle track still open; on-state undefined
- **Location:** DESIGN.md › `toggle-switch`, O-2.
- **Problem:** Off track 1.70:1 light / 2.04:1 dark; the fix (outline border) is only a proposal `[ASSUMPTION]`, and the on-state is undefined. Toggles gate report results ("Loại Giao dịch điều chỉnh") in the NFR-11 reports flow.
- **WCAG:** 1.4.11 Non-text Contrast (AA); 1.4.1 (A).
- **Suggested spine fix:** Close O-2: off = 2px `{colors.outline}` border (4.50:1 on white, 4.96 dark) + `{colors.outline}` thumb; on = `{colors.primary}` track + white thumb with check icon (M3 style) so state does not depend on colour.

### M-10 — Chart palette (O-3) and chart alternatives incomplete
- **Location:** DESIGN.md › Biểu đồ phân bổ, O-3; EXPERIENCE.md › Accessibility Floor (charts), Biểu đồ tài sản ròng (S24), Ngân sách (S18), Xu hướng (S17).
- **Problem:** No contrast rule for chart segments against the track and against each other; legend dots 8px colour-only. The text-alternative rule names "biểu đồ báo cáo" but the net-worth chart sits in Money accounts and budget vs actual / trend placement is open (UX-Q4).
- **WCAG:** 1.4.11 (AA); 1.4.1 (A); 1.1.1 Non-text Content (A).
- **Suggested spine fix:** When closing O-3: each segment ≥ 3:1 against the track or separated by a 2px `{colors.surface}` gap; legend entries always name + value + %; every chart (S16, S17, S18, S24 net worth, widget) has an adjacent or toggleable data list/table and a one-line summary label ("Chi lớn nhất: Ăn uống 4.200.000 đồng, 38%").

### M-11 — User-chosen Income/Expense colours have no contrast guard
- **Location:** DESIGN.md › Colors ("cần cùng kiểm tra này … hành vi ở EXPERIENCE.md"); EXPERIENCE.md › S34 Hiển thị, Accessibility Floor (only "không làm mất ý nghĩa").
- **Problem:** DESIGN defers the check to EXPERIENCE, but EXPERIENCE defines no behaviour. A user can pick colours that fail 4.5:1 for amount text in light or dark, or identical colours for both.
- **WCAG:** 1.4.3 Contrast (Minimum) (AA); 1.4.1 (A).
- **Suggested spine fix:** In S34: offer a curated set of colour pairs, each with a text tone and icon tone that pass 4.5:1 / 3:1 in both modes (like `income-text` / `income`); or derive the text tone automatically to reach 4.5:1; block choosing the same colour for both; "Khôi phục mặc định".

### M-12 — Vietnamese diacritics clipping is an untested assumption on tight line heights
- **Location:** DESIGN.md › Typography (`[ASSUMPTION]` on `label-sm` 11/14, `currency-display` 32/38, `label-md` 12/16 uppercase eyebrow), pills with `padding: 2px 8px`.
- **Problem:** Stacked diacritics on capitals ("Ở", "Ễ", "Ẩ", "Ộ") need roughly 1.35–1.5 line-height; `currency-display` is 1.19 and `display-lg-mobile` 1.29 with negative letter-spacing; the uppercase eyebrow ("CÒN LẠI KỲ NÀY") stacks marks above capitals. Pills / chips with fixed small padding, `ClipRRect` or `overflow: hidden` will cut them, more so at 200%.
- **WCAG:** 1.4.4 (AA); 1.4.12 Text Spacing (AA, web); 1.3.1 (meaning lost if marks cut — "Chi" vs "Chỉ").
- **Suggested spine fix:** Raise `label-sm` to 16px line-height, `label-md` to 18px, `currency-display` to 42px; remove uppercase on the eyebrow for Vietnamese (or add 2px top padding); rule "no vertical clipping on text containers — height grows with content"; add a test string ("Ở Ễ Ậ Ỗ Ữ Ỷ", "CHUYỂN KHOẢN NỘI BỘ") to the acceptance checklist at 100% and 200%.

### M-13 — Fixed-height chrome at 200% (top bar, bottom nav, pills, table header)
- **Location:** DESIGN.md › `top-app-bar` (`height: 64px`), `bottom-nav` (`height: 64px`, labels `label-sm`), `pending-pill`, `transfer-tag`, `private-fund-badge`, `book-table` header.
- **Problem:** At 200%, Vietnamese labels "Trang chủ" / "Báo cáo" (22px) do not fit 78 dp-wide nav slots and wrap inside a fixed 64px bar; the top bar must fit household-switcher ("Nhà Minh ▾") + role chip ("Người ghi") at 2×; "Chờ đồng bộ" pills beside a wrapping row title. NFR-11 only names record + reports, but these bars frame both.
- **WCAG:** 1.4.4 (AA); 1.4.10 (AA, web).
- **Suggested spine fix:** Bars use `minHeight`, not `height`; bottom-nav labels may cap at ~1.3× with the full label in semantics (Material's practice) and an icon-only + tooltip fallback is not allowed; top bar moves the role chip below the switcher when it does not fit; pills wrap onto their own line under the title.

### M-14 — Headings and landmarks for screen-reader navigation not specified
- **Location:** EXPERIENCE.md › Home, S16 Reports, S14; Accessibility Floor.
- **Problem:** Home and Reports are long, sectioned screens (Period card, Templates, Balances, Recent; summary, chart, breakdown, budget). Without heading semantics, screen-reader users must swipe through every item.
- **WCAG:** 1.3.1 (A); 2.4.6 Headings and Labels (AA); 2.4.1 (A) on web.
- **Suggested spine fix:** List required section headings per screen (Home: "Kỳ này", "Ghi nhanh", "Mẫu giao dịch", "Số dư", "Giao dịch gần đây"; Reports: summary, chart, breakdown, budget) marked as headings; day-group headers in Book are headings; desktop exposes navigation / main / complementary landmarks.

---

## Low

### L-01 — `outline` meta text has no headroom
- **Location:** DESIGN.md › contrast table, O-2.
- **Problem:** 4.27:1 on `surface` (fail), 4.502:1 on white (pass by 0.002), 4.08:1 if meta ever lands on `surface-container-low`. Mitigation is proposed but not adopted.
- **WCAG:** 1.4.3 (AA).
- **Suggested spine fix:** Close O-2 by using `{colors.on-surface-variant}` (8.86:1) for meta text; keep `outline` for borders only.

### L-02 — Input boundaries are not identifiable
- **Location:** DESIGN.md › `amount-input` (`surface-container-low` on `surface`, 1.05:1); no text-field component.
- **Problem:** Text fields in S11/S25/S15 have no boundary token; the amount block is invisible as a field to low-vision users.
- **WCAG:** 1.4.11 (AA).
- **Suggested spine fix:** Add a `text-field` component with a 1px `{colors.outline}` border (4.50:1) or M3 underline; focused state 2px `{colors.primary}`; error state `{colors.error}` + icon + text.

### L-03 — Language of parts for mixed Vietnamese / English and user data
- **Location:** EXPERIENCE.md › Foundation (English UI may fall back to Vietnamese strings), Voice and Tone (user data never translated).
- **Problem:** An English-UI user hears Vietnamese fallback strings and category names in an English voice (and vice versa), which is unintelligible.
- **WCAG:** 3.1.1 Language of Page (A); 3.1.2 Language of Parts (AA).
- **Suggested spine fix:** Fallback strings carry the `vi` locale in semantics / `lang`; user data is left in the UI locale (accepted limit) — say so explicitly.

### L-04 — Private fund spoken wording incomplete
- **Location:** EXPERIENCE.md › Accessibility Floor ("Quỹ riêng, ẩn"), `private-fund-badge` (owner view), HV-17 destination picker, UX-Q11, summary-card caption.
- **Problem:** The other-user wording is defined; the owner's view ("chỉ bạn thấy"), the picker entry "Quỹ riêng · Lan" and two private funds of the same person (UX-Q11) are not; the caption "Không gồm Quỹ riêng của người khác" is not tied to the figure it qualifies.
- **WCAG:** 1.3.1 (A); 2.4.6 (AA).
- **Suggested spine fix:** Owner: "[tên Quỹ], Quỹ riêng, chỉ bạn thấy"; picker: "Quỹ riêng của Lan, ẩn tên và số dư"; the lock icon is decorative (excluded from semantics); summary figure semantics include the caption ("… không gồm Quỹ riêng của người khác").

### L-05 — Disabled controls do not expose their reason
- **Location:** EXPERIENCE.md › ⇄ disabled for Private fund destination, batch checkbox disabled (FR-52), Import offline, notification toggle on iPhone web, disabled Save.
- **Problem:** Reasons are shown visually "có lý do" but disabled widgets are often skipped by focus, so keyboard / screen-reader users never reach the reason.
- **WCAG:** 1.3.1 (A); 3.3.2 (A).
- **Suggested spine fix:** Disabled controls stay focusable (or the reason text sits immediately before them in reading order) and expose the reason as semantics hint.

### L-06 — Motion and haptics not specified beyond one statement
- **Location:** EXPERIENCE.md › Accessibility Floor (Giảm chuyển động); DESIGN.md › Elevation (press scale 0.95–0.98); State (skeleton `[ASSUMPTION]`); `pending-pill` `sync` icon.
- **Problem:** Undefined: whether the sync icon spins, skeleton shimmer, sheet / side-panel transitions, and keypad / Save haptics (and whether haptics follow the system setting).
- **WCAG:** 2.3.3 Animation from Interactions (AAA, target); 2.2.2 Pause, Stop, Hide (A) for shimmer > 5 s.
- **Suggested spine fix:** List animations and their reduced-motion fallback (static sync icon, static skeleton, cross-fade instead of slide); haptics only as a supplement, follow system "touch feedback" setting, never the only confirmation.

### L-07 — 11px labels (O-6)
- **Location:** DESIGN.md › `label-sm`, O-6 (bottom-nav labels, chips, pills, table headers).
- **Problem:** 11px is the smallest M3 label size; at 100% it is hard to read for older family members, and it carries table headers and chips, not just badges.
- **WCAG:** Not a WCAG failure; readability / platform norm.
- **Suggested spine fix:** Close O-6 with `label-md` 12px for bottom-nav labels, chips and table headers; keep 11px for pills only.

### L-08 — Orientation not stated
- **Location:** EXPERIENCE.md › Responsive & Platform.
- **Problem:** Nothing says the Android app / PWA supports landscape; a portrait lock harms mounted-device users and foldables.
- **WCAG:** 1.3.4 Orientation (AA).
- **Suggested spine fix:** "Hỗ trợ cả dọc và ngang; S11 ở ngang: bàn phím số bên phải, trường bên trái."

### L-09 — Unsaved form discarded by Esc / Back without confirmation
- **Location:** EXPERIENCE.md › Interaction › Desktop (Esc = đóng form), Chọn nhiều (Back exits).
- **Problem:** A keyboard user pressing Esc to close a dropdown inside the form can lose a typed entry.
- **WCAG:** 3.3.4 Error Prevention (Legal, Financial, Data) (AA, by analogy); 2.1.1.
- **Suggested spine fix:** Esc closes the innermost popup first; closing S11 with unsaved input asks "Bỏ Giao dịch này?" or keeps a draft.

### L-10 — Translucent bars and forced-colours
- **Location:** DESIGN.md › `top-app-bar` (85% + blur), `bottom-nav` (90% + blur).
- **Problem:** Contrast over scrolled content stays ≥ 4.5:1 at these opacities (checked), but OS "Reduce transparency" / high-contrast settings are not honoured.
- **WCAG:** Platform norm; 1.4.3 headroom.
- **Suggested spine fix:** When the OS requests reduced transparency or high contrast, bars become fully opaque `{colors.surface}`.

---

## Not flagged (checked, adequate)

- Recorded contrast ratios and accepted limits (income / expense / pending icons) — mitigation present (sign, shape, text).
- Pending sync: text + icon, per row, spoken in the row sentence.
- Private fund for other users: lock + "Quỹ riêng" + "Quỹ riêng, ẩn" spoken.
- Transfer: neutral colour + "→" + "Transfer" tag + spoken "Techcombank sang MoMo".
- Keypad key spoken labels, two-level breakdown `aria-expanded`, chart text alternative (reports), no swipe to change Period, no pull-to-refresh, confirmation dialogs state count + consequence + reversibility (supports 3.3.4).
