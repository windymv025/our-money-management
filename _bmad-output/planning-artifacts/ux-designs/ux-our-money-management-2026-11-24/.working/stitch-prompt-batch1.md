# Stitch handoff — batch 1

Stitch project: `projects/14218401632678287684` ("OurMoney — UX exploration")
Tạo từ: `.memlog.md` (các quyết định của user) + `.working/extract-prd-addendum.md`. Không đưa màu, font hay hướng hình ảnh nào vào prompt; Stitch tự đề xuất, user chọn.

## Phần chung (gắn vào đầu mọi prompt)

```
Product: OurMoney (working name) — one shared expense book for a whole household in Vietnam.
Spouses (later kids, grandparents) record into the same book and see the same numbers on every
device within seconds, even when recording offline. Each member has a role: Owner, Recorder, Viewer.
It only records money — it never holds or moves real money.

Tone the product must convey (from the PRD): "recording should feel as light as texting";
"Simple"; the feeling of "confidence that the book is right"; never interrupted while recording.

Hard constraints:
- Fully usable offline. Any transaction not yet synced shows a visible "Pending sync" marker
  that disappears once synced.
- Private funds: other members only ever see an unnamed "Private fund".
- Internal transfers between money accounts are one record and never count as income/expense.
- Currency VND, English locale format: ₫20,000 ; dates: Nov 24, 2026.
- Must survive 200% system font size and ~40% longer strings (Vietnamese/English UI).
- Light and dark mode both required.
- Amount field accepts arithmetic (+ − × ÷) and always shows the interpreted amount before saving.

Vocabulary (use exactly): Household, Owner, Recorder, Viewer, Money account (cash, bank, e-wallet,
credit card), Fund (Shared fund / Private fund), Category (two levels, e.g. "Food › Breakfast"),
Transaction (Income / Expense / Internal transfer), Template, Period (custom start day, e.g. the 5th),
Pending sync.

Example household: "Minh's home" — Minh (Owner, Android + laptop), Lan (Recorder, phone web),
Bin (12, Viewer). Money accounts: Cash, Techcombank, MoMo. Funds: "Household spending" (shared).
```

## Prompt theo màn hình

1. **Home (mobile)**: xem nội dung gọi thật trong `stitch-log.md`.
2. **Quick add from Template (mobile, UJ-2)**
3. **Transaction book (mobile)**
4. **Period report (mobile)**
5. **Reconciliation table (desktop web, UJ-3)**
