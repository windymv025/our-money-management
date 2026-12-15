"""Builds nutrition_family_sample.xlsx and nutrition_family_errors.xlsx: a
meal-planning workbook filled with fake data, for the Ăn uống import tests
(Story 21.1; the importer is Story 21.6).

The structure follows docs/nutrition-excel-format.md: a food sheet, and for
each person a meal-plan sheet and a profile sheet. Every number, name and
dish is invented; the family's real workbook is never read. Standard library
only, and the output is deterministic. Run from the repo root:

    python test/fixtures/nutrition/generate_sample.py

The errors variant has the same sheets plus rows that must be reported by
the importer (a dish missing from the food list, a text quantity, an unknown
meal, an impossible date), and its second person's sheets use another name.
"""

import random
import zipfile
from datetime import date, timedelta
from pathlib import Path
from xml.sax.saxutils import escape

HERE = Path(__file__).parent
SAMPLE = HERE / "nutrition_family_sample.xlsx"
ERRORS = HERE / "nutrition_family_errors.xlsx"

FOOD_HEADER = ["Tên", "Đơn vị", "Gram/đơn vị", "Kcal/100 g", "Protein (g/100 g)",
               "Carb (g/100 g)", "Fat (g/100 g)", "Nhóm", "Khẩu phần gợi ý (g)",
               "Kcal/khẩu phần", "Ghi chú", "Tên hiển thị (ngắn)", "⭐ Hay ăn",
               "Thứ tự", "🛒 Đi chợ?", "SL Người A", "SL Người B", "Loại",
               "Hạng mua", "Hạng ngoài"]
PLAN_HEADER = ["Ngày", "Thứ", "Bữa", "Món ăn", "Số lượng", "Thực tế", "Đơn vị",
               "Kcal", "Cách nấu", "Ghi chú"]

# (name, unit, grams per unit, kcal, protein, carb, fat, group, portion g,
#  note, short name, favorite, shopping)
FOODS = [
    ("Cơm trắng", "bát", 160, 130, 2.7, 28, 0.3, "Tinh bột", 160, "", "Cơm", True, "Có"),
    ("Bún tươi", "tô", 200, 110, 1.8, 25, 0.2, "Tinh bột", 200, "", "", False, "Có"),
    ("Bánh mì", "ổ", 80, 265, 9, 49, 3.2, "Tinh bột", 80, "", "", False, "Không"),
    ("Khoai lang luộc", "củ", 130, 86, 1.6, 20, 0.1, "Tinh bột", 130, "", "", False, "Có"),
    ("Yến mạch", "g", 1, 389, 17, 66, 7, "Tinh bột", 40, "Khô", "", False, "Có"),
    ("Ức gà luộc", "g", 1, 165, 31, 0, 3.6, "Thịt - Cá - Trứng", 100, "", "Ức gà", True, "Có"),
    ("Thịt heo nạc", "g", 1, 143, 21, 0, 6, "Thịt - Cá - Trứng", 100, "", "", False, "Có"),
    ("Cá basa phi lê", "miếng", 120, 120, 17, 0, 5.5, "Thịt - Cá - Trứng", 120, "", "", False, "Có"),
    ("Trứng gà", "quả", 50, 143, 12.6, 0.7, 9.5, "Thịt - Cá - Trứng", 50, "", "Trứng", True, "Có"),
    ("Tôm sú", "g", 1, 99, 24, 0.2, 0.3, "Thịt - Cá - Trứng", 100, "", "", False, "Có"),
    ("Rau muống xào", "đĩa", 150, 60, 3, 5, 3, "Rau củ", 150, "Ít dầu", "", False, "Có"),
    ("Cải xanh luộc", "g", 1, 22, 2.2, 3.2, 0.3, "Rau củ", 100, "", "", False, "Có"),
    ("Cà chua", "quả", 120, 18, 0.9, 3.9, 0.2, "Rau củ", 120, "", "", False, "Có"),
    ("Dưa leo", "quả", 200, 15, 0.7, 3.6, 0.1, "Rau củ", 200, "", "", False, "Có"),
    ("Chuối", "quả", 100, 89, 1.1, 23, 0.3, "Trái cây", 100, "", "", True, "Có"),
    ("Táo", "quả", 180, 52, 0.3, 14, 0.2, "Trái cây", 180, "", "", False, "Có"),
    ("Cam", "quả", 150, 47, 0.9, 12, 0.1, "Trái cây", 150, "", "", False, "Có"),
    ("Sữa chua không đường", "hộp", 100, 59, 3.5, 4.7, 3.3, "Sữa - Đồ uống", 100, "", "Sữa chua", False, "Có"),
    ("Sữa tươi không đường", "ly", 200, 61, 3.2, 4.8, 3.3, "Sữa - Đồ uống", 200, "", "", False, "Có"),
    ("Cà phê sữa", "ly", 250, 60, 1.5, 9, 2, "Sữa - Đồ uống", 250, "", "", False, "Không"),
    ("Đậu hũ", "miếng", 80, 76, 8, 1.9, 4.8, "Đậu - Hạt", 80, "", "", False, "Có"),
    ("Hạt điều", "g", 1, 553, 18, 30, 44, "Đậu - Hạt", 20, "", "", False, "Có"),
    ("Đậu phộng rang", "muỗng canh", 10, 567, 26, 16, 49, "Đậu - Hạt", 20, "", "", False, "Có"),
    ("Dầu ăn", "muỗng cà phê", 5, 884, 0, 0, 100, "Dầu mỡ - Gia vị - Ăn vặt", 5, "", "", False, "Có"),
    ("Nước mắm", "muỗng cà phê", 6, 35, 5, 3.6, 0, "Dầu mỡ - Gia vị - Ăn vặt", 6, "", "", False, "Có"),
    ("Bánh quy", "cái", 12, 450, 6, 70, 16, "Dầu mỡ - Gia vị - Ăn vặt", 24, "", "", False, "Không"),
    ("Phở bò", "tô", 450, 70, 4.5, 9, 1.8, "Món ăn Việt", 450, "Ăn ngoài", "Phở", True, "Không"),
    ("Cơm tấm sườn", "suất", 400, 160, 8, 21, 5, "Món ăn Việt", 400, "Ăn ngoài", "", False, "Không"),
    ("Canh chua cá", "chén", 250, 35, 3.5, 3.5, 0.8, "Món ăn Việt", 250, "", "", False, ""),
    ("Gỏi cuốn", "cuốn", 70, 110, 6, 17, 1.5, "Món ăn Việt", 140, "", "", False, ""),
]

MEALS = [("Bữa sáng", 1), ("Bữa trưa", 2), ("Bữa phụ", 3), ("Bữa tối", 4)]
BREAKFAST = ["Bánh mì", "Trứng gà", "Yến mạch", "Sữa chua không đường", "Chuối"]
LUNCH = ["Cơm trắng", "Ức gà luộc", "Rau muống xào", "Cá basa phi lê", "Đậu hũ", "Canh chua cá"]
SNACK = ["Táo", "Cam", "Hạt điều", "Sữa chua không đường", "Chuối"]
DINNER = ["Cơm trắng", "Thịt heo nạc", "Cải xanh luộc", "Tôm sú", "Cà chua", "Gỏi cuốn"]
POOLS = [BREAKFAST, LUNCH, SNACK, DINNER]
UNITS = {f[0]: f[1] for f in FOODS}
COOKING = ["", "luộc", "kho", "xào", "hấp", "nướng", ""]
WEEKDAYS = ["Thứ hai", "Thứ ba", "Thứ tư", "Thứ năm", "Thứ sáu", "Thứ bảy", "Chủ nhật"]
STATUSES = ["✔ Đã ăn", "✖ Không ăn", "", ""]

PEOPLE = {
    "A": dict(sex="Nữ", age=34, height=160, weight=64.5, activity="Vận động nhẹ 1.375",
              goal=58, weeks=16, min_kcal=None, tolerance=10, protein=1.6, fat=25,
              weighs=[64.5, 64.0, 63.4, 63.0, 62.6, 62.1]),
    "B": dict(sex="Nam", age=38, height=174, weight=82, activity="Vận động vừa 1.55",
              goal=76, weeks=20, min_kcal=1600, tolerance=15, protein=1.8, fat=30,
              weighs=[82.0, 81.2, 80.9, 80.1, 79.8, 79.2]),
}
START = date(2026, 12, 1)


def serial(day):
    """The Excel serial number of a day."""
    return (day - date(1899, 12, 30)).days


class Date:
    """A date cell: an Excel serial number shown with a date format."""

    def __init__(self, day):
        self.day = day


def col(index):
    name = ""
    index += 1
    while index:
        index, rest = divmod(index - 1, 26)
        name = chr(65 + rest) + name
    return name


def sheet_xml(rows, strings):
    """The XML of one sheet; [rows] is a dict {row number: {column: value}}."""
    out = ['<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n'
           '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
           "<sheetData>"]
    for number in sorted(rows):
        out.append(f'<row r="{number}">')
        for index in sorted(rows[number]):
            value = rows[number][index]
            ref = f"{col(index)}{number}"
            if value is None:
                continue
            if isinstance(value, Date):
                out.append(f'<c r="{ref}" s="1"><v>{serial(value.day)}</v></c>')
            elif isinstance(value, bool):
                out.append(f'<c r="{ref}"><v>{int(value)}</v></c>')
            elif isinstance(value, (int, float)):
                out.append(f'<c r="{ref}"><v>{value!r}</v></c>')
            else:
                if value not in strings:
                    strings[value] = len(strings)
                out.append(f'<c r="{ref}" t="s"><v>{strings[value]}</v></c>')
        out.append("</row>")
    out.append("</sheetData></worksheet>")
    return "".join(out)


def put(rows, number, values, start=0):
    for offset, value in enumerate(values):
        rows.setdefault(number, {})[start + offset] = value


def food_sheet():
    rows = {}
    put(rows, 1, ["Thực phẩm (dữ liệu bịa)"])
    put(rows, 3, FOOD_HEADER)
    for number, food in enumerate(FOODS, start=4):
        (name, unit, grams, kcal, protein, carb, fat, group, portion, note, short,
         favorite, shopping) = food
        put(rows, number, [name, unit, grams, kcal, protein, carb, fat, group,
                           portion, None, note or None, short or None,
                           "x" if favorite else None, number - 3, shopping or None])
    return rows


def plan_sheet(key, errors):
    rng = random.Random(f"plan-{key}")
    rows = {}
    put(rows, 1, [f"Thực đơn Người {key} (dữ liệu bịa)"])
    put(rows, 3, PLAN_HEADER)
    number = 4
    for offset in range(14):
        day = START + timedelta(days=offset)
        for (meal, _), pool in zip(MEALS, POOLS):
            for index in range(rng.randint(1, 3)):
                food = rng.choice(pool)
                quantity = (rng.choice([50, 80, 100, 150]) if UNITS[food] == "g"
                            else rng.choice([0.5, 1, 1, 1.5, 2]))
                status = STATUSES[(offset + index) % 4] if offset < 8 else ""
                if offset == 9 and meal == "Bữa tối" and index == 0:
                    status = "➕ Phát sinh"
                cooking = COOKING[(offset + index) % len(COOKING)]
                put(rows, number, [Date(day), WEEKDAYS[day.weekday()], meal, food,
                                   quantity, status or None, UNITS[food], None,
                                   cooking or None,
                                   "ít muối" if (offset + index) % 9 == 0 else None])
                number += 1
    if key == "A":
        put(rows, number, [Date(START + timedelta(days=10)), "Thứ", "Bữa phụ",
                           "Bánh quy", 2, "➕ Phát sinh", "cái", None, None, "ăn thêm"])
        number += 1
    if errors:
        bad_day = START + timedelta(days=3)
        put(rows, number, [Date(bad_day), None, "Bữa trưa", "Món không có trong danh sách", 1])
        put(rows, number + 1, [Date(bad_day), None, "Bữa tối", "Cơm trắng", "hai"])
        put(rows, number + 2, [Date(bad_day), None, "Bữa khuya", "Chuối", 1])
        put(rows, number + 3, ["31/02/2026", None, "Bữa sáng", "Bánh mì", 1])
    return rows


def profile_sheet(key):
    person = PEOPLE[key]
    rows = {}
    put(rows, 1, [f"Hồ sơ Người {key} (dữ liệu bịa)"])
    labels = [
        ("Giới tính", person["sex"]),
        ("Tuổi", person["age"]),
        ("Chiều cao (cm)", person["height"]),
        ("Cân nặng hiện tại (kg)", person["weight"]),
        ("Mức độ vận động", person["activity"]),
        ("Ngày bắt đầu", Date(START)),
        ("Cân nặng mơ ước (kg)", person["goal"]),
        ("Thời gian dự kiến (tuần)", person["weeks"]),
        ("Mức calo tối thiểu", person["min_kcal"]),
        ("Dung sai (%)", person["tolerance"]),
        ("Protein (g/kg)", person["protein"]),
        ("Chất béo (%)", person["fat"]),
        ("BMR (công thức, bỏ qua)", None),
    ]
    for number, (label, value) in enumerate(labels, start=3):
        put(rows, number, [label, value], start=1)
    put(rows, 54, ["Ngày cân", "Cân nặng (kg)", None, None, "Ghi chú"], start=1)
    for index, weight in enumerate(person["weighs"]):
        put(rows, 55 + index, [Date(START + timedelta(days=7 * index)), weight,
                               None, None, "buổi sáng" if index == 2 else None],
            start=1)
    return rows


def write(path, second_name, errors):
    sheets = [("✏️ Thực phẩm", food_sheet())]
    for key, name in (("A", "Người A"), ("B", second_name)):
        sheets.append((f"✏️ Thực đơn {name}", plan_sheet(key, errors)))
        sheets.append((f"✏️ Hồ sơ {name}", profile_sheet(key)))
    sheets.append(("Tổng quan", {1: {0: "Chỉ có công thức, bỏ qua"}}))
    strings = {}
    sheet_parts = [sheet_xml(rows, strings) for _, rows in sheets]
    shared = "".join(f"<si><t>{escape(text)}</t></si>" for text in strings)
    count = len(sheets)
    parts = {
        "[Content_Types].xml": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            '<Default Extension="xml" ContentType="application/xml"/>'
            '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
            + "".join(
                f'<Override PartName="/xl/worksheets/sheet{i}.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
                for i in range(1, count + 1))
            + '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
            '<Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>'
            "</Types>"),
        "_rels/.rels": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
            "</Relationships>"),
        "xl/workbook.xml": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
            'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheets>'
            + "".join(
                f'<sheet name="{escape(name)}" sheetId="{i}" r:id="rId{i}"/>'
                for i, (name, _) in enumerate(sheets, start=1))
            + "</sheets></workbook>"),
        "xl/_rels/workbook.xml.rels": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            + "".join(
                f'<Relationship Id="rId{i}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet{i}.xml"/>'
                for i in range(1, count + 1))
            + f'<Relationship Id="rId{count + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
            f'<Relationship Id="rId{count + 2}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/sharedStrings" Target="sharedStrings.xml"/>'
            "</Relationships>"),
        "xl/styles.xml": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            '<fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>'
            '<fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>'
            '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
            '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
            '<cellXfs count="2"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
            '<xf numFmtId="14" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/></cellXfs>'
            "</styleSheet>"),
        "xl/sharedStrings.xml": (
            '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            f'<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="{len(strings)}" uniqueCount="{len(strings)}">'
            + shared + "</sst>"),
    }
    for i, xml in enumerate(sheet_parts, start=1):
        parts[f"xl/worksheets/sheet{i}.xml"] = xml
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as archive:
        for name in sorted(parts):
            info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(info, parts[name].encode("utf-8"))


def main():
    write(SAMPLE, "Người B", errors=False)
    write(ERRORS, "Người C", errors=True)
    print(f"wrote {SAMPLE.name} and {ERRORS.name}")


if __name__ == "__main__":
    main()
