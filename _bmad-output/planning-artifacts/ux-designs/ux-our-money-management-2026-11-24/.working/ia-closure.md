# IA closure — P1 (draft for user review)

Source: `.working/extract-prd-addendum.md` §5 (P1 needs) + journeys UJ-1…UJ-3, UJ-5 (UJ-4, UJ-6 are P3).
Nav shell (accepted): mobile bottom nav Home · Book · [+] · Reports · Household; desktop sidebar Home, Book, Reports,
Money accounts, Funds, Categories, Household & members, Settings.

Legend: ✅ surface + journey · 🟡 surface, journey only partial · ❌ no journey lands here · 🖼 mocked

| # | Need (PRD) | Surface | Where in nav | Journey |
|---|---|---|---|---|
| 1 | Sign in Google/email (FR-1) | Sign-in | entry | ✅ UJ-1 (Minh), UJ-1 climax (Lan via invite link) |
| 2 | Data-processing consent (CR-1) | First-run consent | entry | ✅ UJ-1 |
| 3 | Create Household, Period start day, main currency (FR-3, FR-23) | Create Household flow | entry / Household | ✅ UJ-1 |
| 4 | Import Money Manager: preview, error rows, category mapping (FR-30) | Import wizard | Household › Settings? | ✅ UJ-1 |
| 5 | Invite member: link/code, role, 7-day expiry, revoke (FR-4) | Members + invite; accept-invite screen | Household | ✅ UJ-1 |
| 6 | iPhone web: "Add to Home Screen" guidance (addendum §10) | Post-join tip | after accept invite | ✅ UJ-1 ending |
| 7 | App lock PIN / biometric; forgot PIN → sign in again (FR-2) | Lock screen; security settings | entry / Settings | 🟡 UJ-2 (unlock only) |
| 8 | Home | Home 🖼 | Home | ✅ UJ-2 (opens app → Template) |
| 9 | Quick add from Template, amount `+ − × ÷`, ≤3 steps (FR-16) | Quick add 🖼 | Home Templates row / [+] | ✅ UJ-2 |
| 10 | Pending sync mark (FR-20) | per-transaction pill | everywhere | ✅ UJ-2 |
| 11 | Full transaction form: Income / Expense / Internal transfer, note, Tag (FR-14) | Transaction form | [+] | ✅ UJ-3 (records the transfer) |
| 12 | Book: list, calendar view, search, multi-filter, result totals (FR-25) | Book 🖼 (mobile), Book table 🖼 (desktop) | Book | ✅ UJ-3 |
| 13 | Report by Period, Category, Fund, Money account, Created by (FR-24) | Period report 🖼 | Reports | ✅ UJ-3 |
| 14 | Export CSV / JSON (FR-31) | Export | Reports (CSV) + Settings (JSON)? | 🟡 UJ-3 (CSV only) |
| 15 | Edit history, offline conflict (FR-15) | Transaction history | transaction detail | 🟡 UJ-2 exception only |
| 16 | Recurring transactions, skip/edit one occurrence (FR-17) | Recurring list + form | Household? | ✅ UJ-5 (reminder push is P2) |
| 17 | Money accounts: create/edit/hide, types, opening balance (FR-7) | Money accounts list + form | Household (mobile) / sidebar | 🟡 UJ-3 filters by one, nobody creates one |
| 18 | Adjust balance → Adjustment transaction, excludable from reports (FR-8) | action on Money account | Money account detail | ❌ (PRD says it is needed for UJ-3) |
| 19 | Categories, two levels, create/edit/hide/reorder (FR-12) | Categories | Household / sidebar | 🟡 UJ-1 mapping during import |
| 20 | Funds: Shared / Private, archive (FR-13) | Funds list + form | Household / sidebar | ❌ |
| 21 | Templates management (FR-16) | Templates list + form | Household / Home "Edit" | ❌ (UJ-2 uses one, nobody creates one) |
| 22 | Soft delete 30 days, restore (FR-14) | Trash | ? | ❌ |
| 23 | Change role, remove, transfer Owner, leave Household (FR-6) | Member detail; Household settings | Household | ❌ |
| 24 | Several Households, switch (FR-3 [ASSUMPTION]) | Household switcher | header | ❌ |
| 25 | Sign out warns about unsynced count (FR-1) | Sign-out dialog | Settings | ❌ |
| 26 | Delete account ≤3 taps, two-step confirm, pick new Owner, public web link (FR-31, CR-10) | Delete-account flow + public page | Settings › Account | ❌ |
| 27 | Interface language (FR-43), light/dark (FR-25) | Settings | Settings | ❌ |
| 28 | Forced update below minimum version (FR-36) | Blocking update screen | system | ❌ |
| 29 | Data request / privacy (CR-2 minimal, CR-3) | ? | Settings | ❌ |
