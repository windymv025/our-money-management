"""Builds money_manager_export_sample.xlsx: a Money Manager (Realbyte) Android
Excel export filled with fake data, for the Epic 9 import tests.

The package is written part by part, copying the layout of a real export
(Money Manager Android 4.13.3, December 2026) so that a reader meets the same
quirks as with a real file:
- one sheet "Money Manager", every text cell a shared string, empty text as
  the shared string "";
- the sheet's <dimension ref="A1"/> is wrong (the real file says the same);
- the header row repeats "Account" (column B and column L) and names the main
  currency in column F ("VND");
- column J (Amount) is text in Java Double.toString form ("14000.0",
  "2.55E7"), with a few plain integers ("295000");
- dates are Excel serial numbers with milliseconds, local time, no time zone.

The data is invented. See docs/money-manager-export-format.md for the format.
Run from the repo root (output is deterministic):

    python test/fixtures/money_manager/generate_sample.py
"""

import random
import zipfile
from datetime import datetime, timedelta
from decimal import Decimal
from pathlib import Path
from xml.sax.saxutils import escape

OUT = Path(__file__).with_name("money_manager_export_sample.xlsx")
MAIN_CURRENCY = "VND"
HEADER = ["Date", "Account", "Category", "Subcategory", "Note", MAIN_CURRENCY,
          "Income/Expense", "Tag", "Description", "Amount", "Currency", "Account"]

CASH = "Tiền mặt (Cash)"
BANK = "🏦 Vietcombank"
SHARED = "👨‍👩‍👧 MoMo - Quỹ chung"  # emoji joined with ZWJ
CARD = "💳 Thẻ tín dụng VIB"
USD = "💵 USD Wallet"
GOLD = "🪙 Vàng SJC (chỉ)"
SAVING = "Tiết kiệm 6 tháng"

EXPENSES = [  # (category, subcategory, min, max, accounts)
    ("Food", "Breakfast", 25_000, 60_000, [CASH, SHARED]),
    ("Food", "Lunch", 35_000, 90_000, [CASH, BANK, CARD]),
    ("Food", "Dinner", 80_000, 450_000, [SHARED, CARD]),
    ("Food", "Coffee", 20_000, 65_000, [CASH, BANK]),
    ("Transportation", "Parking", 3_000, 10_000, [CASH]),
    ("Transportation", "Đổ xăng", 60_000, 120_000, [CASH, CARD]),
    ("Shopping", "Mua vật dụng", 50_000, 900_000, [CARD, SHARED]),
    ("Shopping", "", 100_000, 1_500_000, [CARD]),
    ("Nhà cửa", "Điện", 600_000, 1_400_000, [BANK]),
    ("Nhà cửa", "Internet", 220_000, 220_000, [BANK]),
    ("Con cái", "Đồ chơi", 50_000, 400_000, [SHARED]),
    ("Gia đình", "Food", 100_000, 600_000, [SHARED]),  # same subcategory name as under Food
    ("Sức khỏe", "", 80_000, 700_000, [CASH, CARD]),
    ("Other", "", 10_000, 200_000, [CASH]),
]
NOTES = ["", "", "", "", "Bún bò", "Cà phê với đồng nghiệp", "Đi chợ cuối tuần",
         "Mua quà sinh nhật con", "Grab về nhà", "Sữa + tã", 'Áo "đồng phục"',
         "Điện & nước", "Giảm giá <50%"]


def amount_text(value: float) -> str:
    """Java Double.toString for the whole-number amounts Money Manager writes."""
    if abs(value) < 1e7:
        return f"{value:.1f}"
    d = Decimal(int(value))
    exp = d.adjusted()
    mantissa = format(d.scaleb(-exp).normalize(), "f")
    if "." not in mantissa:
        mantissa += ".0"
    return f"{mantissa}E{exp}"


def row(when, account, category, sub, note, main_amount, kind, description="",
        amount=None, currency=MAIN_CURRENCY, plain_amount=False):
    amount = main_amount if amount is None else amount
    text = str(int(amount)) if plain_amount else amount_text(amount)
    return [when, account, category, sub, note, float(main_amount), kind, "",
            description, text, currency, float(amount)]


def build_rows():
    rnd = random.Random(20261206)
    rows = []
    start = datetime(2025, 10, 1)
    for day in range(123):  # 2025-10-01 .. 2026-01-31
        date = start + timedelta(days=day)
        for _ in range(rnd.choice([0, 1, 1, 2, 2, 3])):
            cat, sub, lo, hi, accounts = rnd.choice(EXPENSES)
            value = rnd.randrange(lo, hi + 1, 1_000) if hi > lo else lo
            when = date + timedelta(hours=rnd.randint(6, 22), minutes=rnd.randint(0, 59),
                                    seconds=rnd.randint(0, 59), milliseconds=rnd.randint(0, 999))
            rows.append(row(when, rnd.choice(accounts), cat, sub, rnd.choice(NOTES), value, "Expense"))
        if date.day == 5:  # salary, sometimes in sci notation
            rows.append(row(date + timedelta(hours=9, milliseconds=412), BANK, "Salary", "Lương chính",
                            "", 25_500_000, "Income"))
            rows.append(row(date + timedelta(hours=9, minutes=1, milliseconds=7), BANK, "Salary", "Phụ cấp",
                            "", 1_200_000, "Income"))
            # card payment and transfer to the shared fund: Transfer-Out, Category = target account
            rows.append(row(date + timedelta(hours=20, minutes=15, milliseconds=300), BANK, CARD, "",
                            "Trả thẻ", rnd.randrange(3_000_000, 9_000_000, 1_000), "Transfer-Out"))
            rows.append(row(date + timedelta(hours=20, minutes=16, milliseconds=55), BANK, SHARED, "",
                            "Góp quỹ tháng", 10_000_000, "Transfer-Out"))
        if date.day in (10, 24):  # ATM withdrawal
            rows.append(row(date + timedelta(hours=17, minutes=40, milliseconds=900), BANK, CASH, "", "Rút ATM",
                            rnd.choice([1_000_000, 2_000_000, 3_000_000]), "Transfer-Out"))
        if date.day == 18:  # savings interest with the rate in Description (trailing space kept)
            rows.append(row(date + timedelta(hours=7, minutes=2, milliseconds=128), SAVING, "Lãi suất", "", "",
                            216_000, "Income", description="6.0% / năm "))

    # Edge cases seen in real exports.
    rows += [
        # opening balances recorded as income in a user category
        row(datetime(2025, 10, 1, 8, 0, 0), BANK, "Tài sản có sẵn", "", "Số dư khi bắt đầu dùng app",
            42_350_000, "Income"),
        row(datetime(2025, 10, 1, 8, 0, 0), CASH, "Tài sản có sẵn", "", "", 1_850_000, "Income"),
        # an account in another currency: column F in VND, Amount/Currency/L in USD
        row(datetime(2025, 12, 14, 21, 47, 30, 999000), USD, "Tài sản có sẵn", "", "", 2_630_000, "Income",
            amount=100, currency="USD"),
        # a unit account (gold in chỉ): Currency still says VND, Amount is the unit count
        row(datetime(2025, 11, 2, 10, 30, 12, 40000), GOLD, "Tài sản có sẵn", "", "2 chỉ nhẫn trơn",
            17_200_000, "Income", amount=2),
        # balance adjustments, both directions
        row(datetime(2025, 11, 30, 21, 5, 0, 1000), CASH, "Modified Bal.", "", "", 37_000, "Income"),
        row(datetime(2026, 1, 15, 19, 44, 3, 500000), SHARED, "Modified Bal.", "", "", 12_500, "Expense"),
        # same category name used for income and expense
        row(datetime(2025, 12, 3, 12, 0, 1, 1000), CASH, "Other", "", "Bán đồ cũ", 150_000, "Income"),
        # refund, amount written as a plain integer
        row(datetime(2025, 11, 11, 11, 11, 11, 111000), CARD, "Hoàn tiền", "", "Shopee hoàn tiền", 295_000,
            "Income", plain_amount=True),
        # around midnight: the local date is the date shown, not UTC
        row(datetime(2025, 12, 31, 23, 58, 40, 120000), SHARED, "Food", "Dinner", "Tất niên", 1_250_000, "Expense"),
        row(datetime(2026, 1, 1, 0, 5, 12), CASH, "Transportation", "", "Taxi về nhà", 185_000, "Expense"),
        # a large transfer into savings, with the maturity in Description
        row(datetime(2025, 12, 18, 7, 0, 0, 250000), BANK, SAVING, "", "", 50_000_000, "Transfer-Out",
            description="Đáo hạn: 18/06/2026"),
    ]
    # several rows saved with the same timestamp (one save in the app)
    same = datetime(2025, 12, 13, 9, 41, 52, 318000)
    rows += [
        row(same, SHARED, "Food", "Breakfast", "", 45_000, "Expense"),
        row(same, SHARED, "Food", "Coffee", "", 39_000, "Expense"),
        row(same, CASH, "Transportation", "Parking", "", 5_000, "Expense"),
        row(same, BANK, CASH, "", "", 500_000, "Transfer-Out"),
    ]

    rows.sort(key=lambda r: r[0], reverse=True)
    # The real export is newest first but not strictly: a few rows are a little
    # newer than the row above them.
    for i in (7, 41, 88, 133):
        rows[i + 1][0] = rows[i][0] + timedelta(milliseconds=1)
    return rows


def serial(dt: datetime) -> str:
    return repr((dt - datetime(1899, 12, 30)).total_seconds() / 86400)


def sheet_and_strings(rows):
    strings, index, count = [], {}, 0

    def sid(text):
        nonlocal count
        count += 1
        if text not in index:
            index[text] = len(strings)
            strings.append(text)
        return index[text]

    cols = "ABCDEFGHIJKL"
    out = ['<row r="1">']
    for c, name in zip(cols, HEADER):
        out.append(f'<c r="{c}1" s="1" t="s"><v>{sid(name)}</v></c>')
    out.append("</row>")
    for n, r in enumerate(rows, start=2):
        out.append(f'<row r="{n}">')
        for c, value in zip(cols, r):
            ref = f"{c}{n}"
            if isinstance(value, datetime):
                out.append(f'<c r="{ref}" s="2" t="n"><v>{serial(value)}</v></c>')
            elif isinstance(value, float):
                out.append(f'<c r="{ref}" t="n"><v>{value!r}</v></c>')
            else:
                out.append(f'<c r="{ref}" t="s"><v>{sid(value)}</v></c>')
        out.append("</row>")
    widths = [20, 15, 15, 15, 30, 15, 12, 30, 10, 10, 10, 10]
    col_xml = "".join(f'<col min="{i}" max="{i}" width="{w}.0" outlineLevel="0" customWidth="true" '
                      f'bestFit="false"/>' for i, w in enumerate(widths, start=1))
    sheet = (
        '<?xml version="1.0" encoding="UTF-8"?><worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
        'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><sheetPr filterMode="false">'
        '<pageSetUpPr fitToPage="false" autoPageBreaks="false"/></sheetPr><dimension ref="A1"/><sheetViews>'
        '<sheetView workbookViewId="0"></sheetView></sheetViews><sheetFormatPr defaultRowHeight="15.0"/>'
        f'<cols>{col_xml}</cols><sheetData>{"".join(out)}</sheetData>'
        '<pageMargins bottom="0.75" footer="0.3" header="0.3" left="0.7" right="0.7" top="0.75"/>'
        '<pageSetup paperSize="1" scale="100" fitToWidth="1" fitToHeight="1" firstPageNumber="0" '
        'useFirstPageNumber="false" blackAndWhite="false" orientation="portrait"/><headerFooter differentFirst="false" '
        'differentOddEven="false"><oddHeader></oddHeader><oddFooter></oddFooter></headerFooter></worksheet>')
    sst = ('<?xml version="1.0" encoding="UTF-8" standalone="yes"?><sst xmlns="http://schemas.openxmlformats.org/'
           f'spreadsheetml/2006/main" count="{count}" uniqueCount="{len(strings)}">'
           + "".join(f'<si><t xml:space="preserve">{escape(s)}</t></si>' for s in strings) + "</sst>")
    return sheet, sst


STATIC = {
    "[Content_Types].xml": (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/'
        '2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships'
        '+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/sharedStrings.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/><Override '
        'PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
        '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.'
        'sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-'
        'officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/docProps/core.xml" ContentType="application/'
        'vnd.openxmlformats-package.core-properties+xml"/><Override PartName="/docProps/app.xml" ContentType="application'
        '/vnd.openxmlformats-officedocument.extended-properties+xml"/></Types>'),
    "docProps/app.xml": (
        '<?xml version="1.0" encoding="UTF-8"?><Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/'
        'extended-properties"><Application>Money Manager</Application></Properties>'),
    "docProps/core.xml": (
        '<?xml version="1.0" encoding="UTF-8" standalone="no"?><cp:coreProperties xmlns:cp="http://schemas.openxmlformats'
        '.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://'
        'purl.org/dc/terms/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dc:creator>Money Manager</dc:creator>'
        '<dcterms:created xsi:type="dcterms:W3CDTF">2026-02-01T08:56:06.076Z</dcterms:created></cp:coreProperties>'),
    "_rels/.rels": (
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/'
        'package/2006/relationships"><Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/'
        'relationships/extended-properties" Target="docProps/app.xml"/><Relationship Id="rId2" Type="http://schemas.'
        'openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>'
        '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument"'
        ' Target="xl/workbook.xml"/></Relationships>'),
    "xl/workbook.xml": (
        '<?xml version="1.0" encoding="UTF-8"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"'
        ' xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><workbookPr date1904="false"/>'
        '<bookViews><workbookView activeTab="0"/></bookViews><sheets><sheet name="Money Manager" r:id="rId3" '
        'sheetId="1"/></sheets><definedNames></definedNames></workbook>'),
    "xl/_rels/workbook.xml.rels": (
        '<?xml version="1.0" encoding="UTF-8" standalone="no"?><Relationships xmlns="http://schemas.openxmlformats.org/'
        'package/2006/relationships"><Relationship Id="rId1" Target="sharedStrings.xml" Type="http://schemas.'
        'openxmlformats.org/officeDocument/2006/relationships/sharedStrings"/><Relationship Id="rId2" Target="styles.xml"'
        ' Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles"/><Relationship Id="rId3" '
        'Target="worksheets/sheet1.xml" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/'
        'worksheet"/></Relationships>'),
    "xl/styles.xml": (
        '<?xml version="1.0" encoding="UTF-8"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/'
        'main"><numFmts count="2"><numFmt numFmtId="165" formatCode="MM/dd/yyyy HH:mm:ss"/><numFmt numFmtId="166" '
        'formatCode="MM/dd/yyyy"/></numFmts><fonts count="1"><font><sz val="11.00"/><color rgb="FF000000"/><name '
        'val="Calibri"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill'
        ' patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="C0C0C0"/></patternFill>'
        '</fill></fills><borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border><border><left '
        'style="thin"></left><right style="thin"></right><top style="thin"></top><bottom style="thin"></bottom>'
        '<diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>'
        '</cellStyleXfs><cellXfs count="4"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf '
        'numFmtId="0" fontId="0" fillId="2" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment '
        'horizontal="center" vertical="center"/></xf><xf numFmtId="165" fontId="0" fillId="0" borderId="0" xfId="0"/>'
        '<xf numFmtId="166" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs><dxfs count="0"></dxfs></styleSheet>'),
}


def main():
    sheet, sst = sheet_and_strings(build_rows())
    parts = {"xl/worksheets/sheet1.xml": sheet, **STATIC, "xl/sharedStrings.xml": sst}
    order = ["xl/worksheets/sheet1.xml", "[Content_Types].xml", "docProps/app.xml", "docProps/core.xml",
             "_rels/.rels", "xl/workbook.xml", "xl/_rels/workbook.xml.rels", "xl/sharedStrings.xml", "xl/styles.xml"]
    with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED) as z:
        for name in order:
            info = zipfile.ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            z.writestr(info, parts[name].encode("utf-8"))
    print(f"wrote {OUT}")


if __name__ == "__main__":
    main()
