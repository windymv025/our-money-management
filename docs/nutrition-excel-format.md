# Nutrition Excel format

The module "Ăn uống" (Meals) imports the family's meal-planning workbook (PRD FR-78, spine AD-35, Story 21.6). This page describes the **structure only**: sheet names, header rows and columns. It holds no real names, weights or values. The real family file is never committed, copied into fixtures or logged; tests use the synthetic workbook made by `test/fixtures/nutrition/generate_sample.py` (Story 21.1), with fake people "Người A" and "Người B".

## Sheets the importer reads

| Sheet name pattern | Count | What the importer takes |
|---|---|---|
| `✏️ Thực phẩm` (contains "Thực phẩm") | one | the food list |
| `✏️ Thực đơn <name>` | one per person | that person's meal plan |
| `✏️ Hồ sơ <name>` | one per person | that person's profile and weight log |

- `<name>` is free text. The importer finds people by these patterns (the "✏️ " prefix is optional), pairs a "Thực đơn" sheet with the "Hồ sơ" sheet of the same normalized name, and asks the user which household member or profile each person maps to. No person name is hard-coded.
- Every other sheet (overview, charts, shopping, chart data) holds formulas only and is ignored. The app recomputes every formula column itself (PRD FR-73, FR-75, FR-77).
- Header row is row 3 on the food and meal-plan sheets; data starts at row 4. The importer locates columns by header text when present, falling back to the letters below.

## `✏️ Thực phẩm` (food list)

| Col | Header | Type | Imported as |
|---|---|---|---|
| A | Tên | text | `name` |
| B | Đơn vị | text (bát, bịch, chai, chén, cuốn, cái, cây, củ, g, gói, hộp, lon, ly, lá, lát, miếng, muỗng, muỗng canh, muỗng cà phê, mẹt, phần, quả, suất, trái, tép, tô, viên, xiên, đĩa, ổ) | `unit` |
| C | Gram/đơn vị | number | `grams_per_unit` (1 when the unit is g or the cell is empty or 0) |
| D | Kcal/100 g | number | `kcal_per_100g` |
| E | Protein (g/100 g) | number (empty counts as 0) | `protein_per_100g` |
| F | Carb (g/100 g) | number | `carb_per_100g` |
| G | Fat (g/100 g) | number | `fat_per_100g` |
| H | Nhóm | text: Dầu mỡ - Gia vị - Ăn vặt, Món ăn Việt, Rau củ, Sữa - Đồ uống, Thịt - Cá - Trứng, Tinh bột, Trái cây, Đậu - Hạt | `group` |
| I | Khẩu phần gợi ý (g) | number | `portion_g` |
| J | Kcal/khẩu phần | formula | ignored (recomputed) |
| K | Ghi chú | text | `note` |
| L | Tên hiển thị (ngắn) | text | `short_name` |
| M | ⭐ Hay ăn | "x" or empty | `favorite` |
| N | Thứ tự | number | `sort_order` |
| O | 🛒 Đi chợ? | Có / Không / empty | `shopping`: Không → `ready_made`, otherwise `cook` (assumption, PRD Q-NUT-3) |
| P, Q | SL <person> | formula | ignored |
| R | Loại | formula / helper | ignored |
| S | Hạng mua | formula | ignored |
| T | Hạng ngoài | formula | ignored |

## `✏️ Thực đơn <name>` (meal plan)

| Col | Header | Imported as |
|---|---|---|
| A | Ngày | `occurred_on` (date cell or `dd/mm/yyyy` text) |
| B | Thứ | formula, ignored |
| C | Bữa | `meal`: Bữa sáng → `breakfast`, Bữa trưa → `lunch`, Bữa phụ → `snack`, Bữa tối → `dinner`; anything else is a row error |
| D | Món ăn | `food_id`, matched by name against the food sheet and the household's foods; no match is a row error |
| E | Số lượng | `quantity` (in the food's unit; must be a number > 0) |
| F | Thực tế | `status`: "✔ …" → `eaten`; "✖ …" → `skipped`; "➕ …" → `unplanned: true`, `eaten`; empty → `open`; other text → `open` with a warning |
| G | Đơn vị | formula, ignored |
| H | Kcal | formula, ignored |
| I | Cách nấu | `cooking` |
| J | Ghi chú | `note` |
| K–Y | formulas | ignored |

Rows with an empty date and an empty dish are skipped silently. A bad row is reported with its sheet, row number and reason, and is not imported; the other rows are. Meal order within a day is breakfast, lunch, snack, dinner.

## `✏️ Hồ sơ <name>` (profile and weight log)

Profile fields: label in column B, value in column C, rows 3–49. The importer matches by the start of the label text, ignoring case, extra spaces and any unit in parentheses:

| Label | Imported as |
|---|---|
| Giới tính | `sex` (Nam → `male`, Nữ → `female`) |
| Tuổi | `age` |
| Chiều cao (cm) | `height_cm` |
| Cân nặng hiện tại (kg) | `start_weight_kg` |
| Mức độ vận động | `activity`: Ít vận động 1.2, Vận động nhẹ 1.375, Vận động vừa 1.55, Vận động nhiều 1.725, Rất nhiều 1.9 |
| Ngày bắt đầu | `plan_start_on` |
| Cân nặng mơ ước (kg) | `goal_weight_kg` |
| Thời gian dự kiến (tuần) | `plan_weeks` |
| Mức calo tối thiểu | `min_kcal_override` (only when typed; empty means the default by sex) |
| Dung sai (%) | `tolerance_pct` |
| Protein (g/kg) | `protein_g_per_kg` |
| Chất béo (%) | `fat_pct` |

Other rows in that block (BMR, TDEE, targets, assessment and so on) are formulas and are ignored.

Weight log: rows 55–254, column B Ngày cân → `occurred_on`, column C Cân nặng (kg) → `weight_kg`, column F Ghi chú → `note`. Columns D–E are formulas and are ignored. Empty rows are skipped.

## Re-import and undo

Each imported record gets a deterministic UUID v5 (spine AD-35), so importing the same file again creates nothing new. Records already in the app keep the app's version; for foods whose numbers differ, the preview offers "Keep the app's version" (default) or "Update from the file". Every record of one import carries the same `import_batch_id`, and "Undo import" soft-deletes them (the foods an import only updated keep their own batch and stay changed). Importing the same file again after an undo restores the deleted records (within 30 days) instead of creating new ones.
