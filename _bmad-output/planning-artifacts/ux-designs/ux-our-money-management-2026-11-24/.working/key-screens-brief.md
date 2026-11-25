# Brief: key-screen mocks (Finalize, 2026-11-25)

Workspace U = `_bmad-output/planning-artifacts/ux-designs/ux-our-money-management-2026-11-24/`.
Renderer contract: `.claude/skills/bmad-ux/assets/key-screens.md` (read it). Spines win over mocks.

## Read first
- `U/DESIGN.md` (tokens incl. `-dark` twins, components, chart palette) and `U/EXPERIENCE.md` (IA, Component Patterns, State Patterns, behaviour tables HV-*, Voice and Tone vocabulary table, Key Flows).
- `U/.memlog.md` (decisions; newest wins).
- The old Stitch-based mock for your screen in `U/.working/mock-0N-*.html` (layout reference only — it predates the new Fund model and theme decisions).
- Product source when needed: `_bmad-output/planning-artifacts/prds/prd-our-money-management-2026-11-24/prd.md`.

## Rules
- Output `U/.working/key-{slug}.html`, one file per screen. Self-contained: inline CSS only, no JS, no network (no Tailwind CDN, no web fonts; `font-family: "Plus Jakarta Sans", system-ui, …`; icons as inline SVG or Unicode). Realistic device frame (phone 390 px wide, or a 1440 px browser for desktop).
- A comment block at the top of `<style>` names the spine sections that govern the screen (EXPERIENCE surface S-id, Component Patterns rows, State rows, HV tables, Key Flow steps; DESIGN components).
- Apply decided tokens exactly (theme A light; render dark as a second column only where your task says so). Amount text uses `income-text` / `expense-text`; icons/fills use `income` / `expense`; amber only for Pending sync; charts use `chart-1…8` + `chart-line`.
- Copy: English UI labels (user decision for mocks), vocabulary exactly as EXPERIENCE.md's Voice and Tone table (Household, Owner, Recorder, Viewer, Money account, Fund, Shared fund, Private fund, Category "Food › Groceries", Transaction, Income, Expense, Internal transfer, Template, Period, Pending sync, Remaining, Refund…). Amounts `₫392,000`, dates `Nov 24, 2026`.
- Data: Minh's home — Minh (Owner), Lan (Recorder), Bin (Viewer). Money accounts: Cash, Techcombank, MoMo, credit card "VIB Card", Shared fund "Household spending fund" (Quỹ chi tiêu nhà), Lan's Private fund (others see "Lan's private fund"). Period Nov 5 – Dec 4, 2026 (starts on the 5th). Keep every number on a screen arithmetically consistent.
- New Fund model everywhere: NO Fund field on transactions; Funds are Money accounts; others never see a Private fund's inner Income/Expense, only transfers in/out labelled "Lan's private fund"; Internal transfers have no Category and no Fund, carry an optional fee, never count as Income/Expense except FR-50 transfer-as-expense accounts; refunds show "+₫25,000" in income-text with a "Refund" tag under the expense Category.
- Accessibility per spines: 48 px targets, selected state not by colour alone, visible focus ring where a focused state is shown, text never colour-only.
- Do not invent layout or patterns that are not in the spines / memlog / old mock. If something needed is undecided, leave it out and list it in your report.

## Report (compact)
Per file: path, one-line caption, spine sections illustrated, anything left out or found inconsistent in the spines.
