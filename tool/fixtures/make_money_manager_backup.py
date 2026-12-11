"""Builds the synthetic Money Manager backup used by the Story 9.5 tests.

Writes test/fixtures/money_manager/money_manager_backup_sample.mmbak: a
SQLite 3 file with the exact schema of a Money Manager (Realbyte) Android
4.13.3 backup (`.mmbak`) and a small set of invented data. Every name, memo,
amount, date and uid below is made up; nothing comes from a real backup. The
dates are in 2019-2020 on purpose. The format is described in
docs/money-manager-backup-format.md.

Run from the repository root (Python 3, standard library only):

    python tool/fixtures/make_money_manager_backup.py

The output is deterministic: the same script always gives the same rows.
"""

from __future__ import annotations

import datetime as dt
import pathlib
import random
import sqlite3
import uuid
from decimal import Decimal

# PRAGMA user_version of the real backup (the Money Manager database version).
USER_VERSION = 19

# The schema of a Money Manager 4.13.3 backup, copied statement by statement
# (DDL only, in creation order) from `sqlite_master` of a real backup. The
# whitespace is kept as Money Manager wrote it. `sqlite_sequence` is created
# by SQLite itself with the first AUTOINCREMENT table.
SCHEMA_DDL = [
    'CREATE TABLE android_metadata (locale TEXT)',
    'CREATE TABLE MESSAGEMACRO2 ( AID \t\t\t        INTEGER PRIMARY KEY autoincrement , uid              TEXT , conAssetUid \t    TEXT , MACROASSETNAME   VARCHAR , MACROTYPE \t\t    INTEGER , SMS_TEL \t\t      VARCHAR , MODIDATE \t\t    VARCHAR , USEYN\t\t\t      VARCHAR , APP_PACKAGE\t    VARCHAR , APP_NAME         VARCHAR , ORDERSEQ\t\t      INTEGER , utime\t\t        real , isSynced           integer , syncTime           real , syncVersion        integer  )',
    'CREATE TABLE INOUTCOME (AID \t\t\t            INTEGER PRIMARY KEY , uid                  TEXT , assetUid             TEXT , CARDDIVIDMONTH   VARCHAR , ctgUid      \t    TEXT , toAssetUid\t\t      TEXT , ZCONTENT \t\t    VARCHAR , ZDATE \t\t\t      VARCHAR , WDATE \t\t\t      VARCHAR , wtime \t\t\t      TEXT , paid \t\t\t      TEXT , DO_TYPE \t\t      VARCHAR , ZMONEY \t\t      VARCHAR , txUidTrans \t    TEXT , ZDATA \t\t\t      VARCHAR , SMS_RDATE\t\t    VARCHAR , IN_ZMONEY \t\t    VARCHAR , ASSET_NIC \t\t  VARCHAR , CATEGORY_NAME \t  VARCHAR , cardDivideUid \t \t\t      TEXT , CARD_DIVIDE_MONTH_STR \t \tVARCHAR , MARK     \t\t\t\t \t      INTEGER , txUidFee              \t \t  TEXT , SMS_ORIGIN         \t \t  VARCHAR , SMS_PARSE_CONTENT\t\t\t  VARCHAR , IS_DEL\t\t\t\t\t \t        INTEGER , UTIME\t\t\t\t\t\t        INTEGER , currencyUid              TEXT , AMOUNT_ACCOUNT           REAL  , lat TEXT , lng TEXT , gstd TEXT , isSynced           integer , syncTime           real , syncVersion        integer  )',
    'CREATE TABLE ASSETS (ID \t    \t                  integer primary key autoincrement , CARD_DAY_FIN  \t              varchar , CARD_DAY_PAY  \t              varchar , NIC_NAME                     varchar , ORDERSEQ\t\t                  integer , ZDATA                        varchar , ZDATA1                       varchar , ZDATA2                       varchar , IS_TRANS_EXPENSE             INTEGER , IS_CARD_AUTO_PAY             INTEGER , APP_PACKAGE                  varchar , APP_NAME                     varchar , SMS_TEL                      varchar , SMS_STRING                   varchar , A_UTIME     \t                INTEGER , CARD_USAGE_HURDLE_TYPE \t        integer , CARD_USAGE_HURDLE_START_DATE     real , CARD_USAGE_HURDLE_AMOUNT\t        real , uid         \t                TEXT , currencyUid                  TEXT , cardAssetUid \t              TEXT , groupUid                     TEXT , isSynced           integer , syncTime           real , syncVersion        integer )',
    'CREATE TABLE ZCATEGORY (ID \t              integer primary key autoincrement , C_IS_DEL \t        integer , C_UTIME     \t      INTEGER , uid                TEXT , NAME\t \t            varchar , ORDERSEQ  \t        integer , TYPE               integer , STATUS             integer , pUid               TEXT , isSynced           integer , syncTime           real , syncVersion        integer  )',
    'CREATE TABLE ZETC (Z_PK             integer primary key autoincrement , uid              TEXT , E_UTIME     \t    INTEGER , ZDATATYPE \t      integer , ZDATA     \t      varchar , ZZDATA           varchar , ZZDATA1          varchar , ZZDATA2          varchar , dataTypeKey      varchar , isDel              integer , isSynced           integer , syncTime           real , syncVersion        integer  )',
    'CREATE TABLE REPEATTRANSACTION ( DEVICE_ID \t\t\t  INTEGER PRIMARY KEY autoincrement , uid    \t \t\t    TEXT , IS_DEL\t\t\t \t    INTEGER , USETIME\t\t\t    INTEGER , MARK\t\t\t \t      INTEGER , END_DATE\t\t \t    INTEGER , NEXT_DATE\t\t\t  INTEGER , DO_TYPE\t\t \t    INTEGER , REPEAT_TYPE\t\t  INTEGER , assetUid    \t\t  TEXT , toAssetUid \t\t  TEXT , ctgUid      \t    TEXT , currencyUid      TEXT , AMOUNT_SUB\t\t\t  REAL\t , MEMO\t\t\t\t      VARCHAR , PAYEE\t\t\t\t    VARCHAR , isSynced         integer , syncTime         real , syncVersion      integer  )',
    'CREATE TABLE FAVTRANSACTION ( DEVICE_ID \t\t\t    INTEGER PRIMARY KEY autoincrement , uid\t \t\t          TEXT , IS_DEL\t\t\t \t      INTEGER , USETIME\t\t\t      INTEGER , MARK\t\t\t \t        INTEGER , DO_TYPE\t\t    \t  INTEGER , assetUid \t\t      TEXT , toAssetUid\t\t      TEXT , ctgUid      \t      TEXT , AMOUNT_SUB\t\t\t    REAL\t , currencyUid        INTEGER , MEMO\t\t\t\t        VARCHAR , PAYEE\t\t\t\t      VARCHAR , ORDERSEQ\t\t\t      INTEGER , isSynced           integer , syncTime           real , syncVersion        integer  )',
    'CREATE TABLE ASSETGROUP ( DEVICE_ID \t\t\t  INTEGER PRIMARY KEY autoincrement , uid              TEXT , IS_DEL\t\t\t  \t  INTEGER , USETIME\t\t\t    INTEGER , ACC_GROUP_NAME\t\tVARCHAR , TYPE\t\t \t\t      INTEGER , ORDERSEQ\t\t\t    INTEGER , isSynced           integer , syncTime           real , syncVersion        integer  )',
    'CREATE TABLE SMS_RAW_READ (ID\t\t\t              integer primary key autoincrement , uid                  TEXT , RDATE \t\t            varchar , ZDATE \t\t            integer , TEL\t \t\t            varchar , ZDATA \t\t            varchar , MACROTYPE\t          integer , assetUid             TEXT , toAssetUid           TEXT , NOTIFY_TYPE          integer , AMOUNT               varchar , TEXT_PARSING_TIME    integer , ASSETNAME\t          varchar , TYPE \t\t            varchar , MMSID\t\t            integer , APP_PACKAGE          varchar , APP_NAME             varchar , SENDER_NAME          varchar , IS_DEL\t\t            integer  , utime\t\t            real , isSynced           integer , syncTime           real , syncVersion        integer )',
    'CREATE TABLE PHOTO ( DEVICE_ID \t\t\t  INTEGER PRIMARY KEY autoincrement , uid    \t \t\t    TEXT , IS_DEL\t\t\t \t    INTEGER , USETIME\t\t\t    INTEGER , txUid\t\t \t      TEXT , FILE_SIZE\t\t  \tINTEGER , FILE_PATH\t\t \t  VARCHAR , FILE_NAME  \t  \tVARCHAR , ORG_FILE_NAME  \tVARCHAR , ORG_FILE_PATH\t\tVARCHAR  , isSynced           integer , syncTime           real , syncVersion        integer  )',
    'CREATE TABLE BUDGET (ID\t\t\t          integer primary key autoincrement , uid   \t\t        TEXT , targetUid   \t\t  TEXT , DO_TYPE\t \t      integer , PERIOD_TYPE     \tinteger , IS_TOTAL         integer , IS_DEL\t\t        integer , TRANSFER_TYPE    integer , ORDER_SEQ        integer , MODIFY_DATE      integer , isSynced           integer , syncTime           real , syncVersion        integer )',
    'CREATE TABLE BUDGET_AMOUNT (ID\t\t\t          integer primary key autoincrement , uid              text , budgetUid       TEXT , IS_DEL\t\t        integer , AMOUNT \t\t      real  , BUDGET_PERIOD    integer , MODIFY_DATE      integer , isSynced           integer , syncTime           real , syncVersion        integer )',
    'CREATE TABLE CURRENCY (ID\t\t\t              integer primary key autoincrement , uid       \t\t        varchar , NAME \t\t            varchar , ISO                  varchar , MAIN_ISO             varchar , IS_DEL\t\t            integer , ORDER_SEQ            integer , RATE                 real    , SYMBOL               varchar , INSERT_TYPE \t \t      varchar , SYMBOL_POSITION \t \t  varchar , IS_MAIN_CURRENCY \t  integer , IS_SHOW       \t \t    integer , MODIFY_DATE          integer , DECIMAL_POINT        integer , isSynced           integer , syncTime           real , syncVersion        integer )',
    'CREATE TABLE MEMO (id\t\t\t                integer primary key autoincrement , uid   \t\t              text , title \t\t              text , content                text , memoTime               real , memoDate    \t\t        text , pinned                 integer , pinnedTime             real , orderSeq \t            integer , color       \t \t        text   , isDel \t \t              integer , utime                  real    , isSynced           integer , syncTime           real , syncVersion        integer )',
    'CREATE TABLE TAG (id\t\t\t                integer primary key autoincrement , uid   \t\t              text , name \t\t              text , orderSeq \t            integer , isDel \t \t              integer , utime                  real    , isSynced           integer , syncTime           real , syncVersion        integer )',
    'CREATE TABLE TX_TAG (id\t\t\t                integer primary key autoincrement , uid   \t\t              text , txUid   \t\t            text , tagUid   \t\t          text , objName   \t\t          text , orderSeq \t            integer , isDel \t \t              integer , utime                  real    , isSynced               integer , syncTime               real , syncVersion            integer )',
    'CREATE TABLE CODE_DATA (id\t\t\t                integer primary key autoincrement , uid   \t\t              text , code   \t\t            text , data   \t  \t          text , num       \t            integer , isDel \t \t              integer , utime                  real    , ctime                  real    , isSynced               integer , syncTime               real , syncVersion            integer )',
    'CREATE TABLE CODE_LINK (id\t\t\t                integer primary key autoincrement , uid   \t\t              text , codeUid     \t\t        text , tableName   \t\t        text , tableUid   \t  \t      text , orderSeq       \t      integer , isDel \t \t              integer , utime                  real    , ctime                  real    , isSynced               integer , syncTime               real , syncVersion            integer )',
    'CREATE INDEX MESSAGEMACRO2_IDX1 ON MESSAGEMACRO2 (SMS_TEL)',
    'CREATE INDEX INOUTCOME_IDX2 ON INOUTCOME (DO_TYPE)',
    'CREATE INDEX INOUTCOME_IDX3 ON INOUTCOME (ZDATE)',
    'CREATE INDEX INOUTCOME_IDX4 ON INOUTCOME (WDATE)',
    'CREATE INDEX INOUTCOME_IDX5 ON INOUTCOME (SMS_RDATE)',
    'CREATE INDEX SMS_RAW_READ_IDX1 ON SMS_RAW_READ (ZDATE)',
    'CREATE INDEX SMS_RAW_READ_IDX2 ON SMS_RAW_READ (ZDATA)',
    'CREATE INDEX SMS_RAW_READ_IDX3 ON SMS_RAW_READ (RDATE)',
    'CREATE INDEX INOUTCOME_IDX6 ON INOUTCOME (UTIME)',
    'CREATE INDEX INOUTCOME_IDX7 ON INOUTCOME (assetUid)',
    'CREATE INDEX INOUTCOME_IDX8 ON INOUTCOME (ctgUid)',
    'CREATE INDEX INOUTCOME_IDX9 ON INOUTCOME (currencyUid)',
    'CREATE INDEX SMS_RAW_READ_IDX4 ON SMS_RAW_READ (assetUid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_INOUTCOME_UID ON INOUTCOME (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_CURRENCY_UID ON CURRENCY (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_ASSETGROUP_UID ON ASSETGROUP (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_ASSETS_UID ON ASSETS (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_CATEGORY_UID ON ZCATEGORY (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_PHOTO_UID ON PHOTO (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_FAV_UID ON FAVTRANSACTION (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_REPEAT_UID ON REPEATTRANSACTION (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_MACRO_UID ON MESSAGEMACRO2 (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_ETC_UID ON ZETC (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_SMS_UID ON SMS_RAW_READ (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_BUDGET_UID ON BUDGET (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_BUDGET_AMT_UID ON BUDGET_AMOUNT (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_MEMO_UID ON MEMO (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_TAG_UID ON TAG (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_TX_TAG_UID ON TX_TAG (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_CODE_LINK_UID ON CODE_LINK (uid)',
    'CREATE UNIQUE INDEX UNIQUE_IDX_CODE_DATA_UID ON CODE_DATA (uid)',
    'CREATE INDEX TX_TAG_IDX1 ON TX_TAG (txUid)',
]


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

SEED = 20191105
LOCAL = dt.timezone(dt.timedelta(hours=7))  # the phone's time zone (Vietnam)

rng = random.Random(SEED)


def new_uuid() -> str:
    """A random (version 4) UUID in lower case, like Money Manager writes."""
    return str(uuid.UUID(int=rng.getrandbits(128), version=4))


def tag_uid() -> str:
    """Tag uids are not UUIDs: lower-case words joined by underscores."""
    words = ["".join(rng.choice("abcdefghijklmnopqrstuvwxyz") for _ in range(n))
             for n in (6, 4, 7)]
    return "_".join(words)


def epoch_ms(local: dt.datetime) -> int:
    return int(local.replace(tzinfo=LOCAL).timestamp() * 1000)


def java_double(value: float) -> str:
    """The text Java's Double.toString gives: `14000.0`, `12.5`, `2.5E7`."""
    if value == 0:
        return "0.0"
    if 1e-3 <= abs(value) < 1e7:
        text = repr(float(value))
        return text if "." in text or "e" in text else text + ".0"
    d = Decimal(repr(float(value))).normalize()
    sign, digits, exponent = d.as_tuple()
    digits = "".join(map(str, digits))
    power = len(digits) - 1 + exponent
    mantissa = digits[0] + "." + (digits[1:] or "0")
    return ("-" if sign else "") + f"{mantissa}E{power}"


# ---------------------------------------------------------------------------
# Invented data
# ---------------------------------------------------------------------------

BASE_TIME = epoch_ms(dt.datetime(2018, 12, 20, 9, 15, 0))

# Currencies. Money Manager names the uid "<main ISO>_<ISO>" for ISO
# currencies; a currency the user creates (no ISO code) gets a UUID.
CUR_MAIN = "VND_VND"
CUR_USD = "VND_USD"
CUR_GOLD = new_uuid()
CURRENCIES = [
    # uid, NAME, ISO, RATE, SYMBOL, INSERT_TYPE, SYMBOL_POSITION, IS_MAIN, DECIMAL_POINT
    (CUR_MAIN, "Đồng thử nghiệm", "VND", 1.0, "đ", "I", "S", 1, 0),
    (CUR_USD, "Đô la thử nghiệm", "USD", 23187.25, "$", "I", "P", 0, 2),
    (CUR_GOLD, "Lượng vàng giả", "", 4150000.0, "lg ✨", "C", "S", 0, 0),
]
DECIMALS = {c[0]: c[8] for c in CURRENCIES}

# Account groups: the built-in groups have uid == TYPE as text; groups the
# user adds have a UUID uid and TYPE 0 (or the type they picked).
GROUPS = [
    # uid, name, TYPE, ORDERSEQ
    ("11", "Tiền túi thử", 11, 0),
    ("1", "Ngân hàng giả lập", 1, 1),
    ("2", "Thẻ tín dụng mẫu", 2, 2),
    ("3", "Thẻ ghi nợ mẫu", 3, 3),
    ("4", "Gửi góp thử", 4, 4),
    ("5", "Vay mượn mẫu", 5, 5),
    ("6", "Trả trước mẫu", 6, 6),
    ("7", "Linh tinh mẫu", 7, 7),
    ("8", "Đầu tư mẫu", 8, 8),
    ("9", "Thấu chi mẫu", 9, 9),
    ("10", "Bảo hiểm mẫu", 10, 10),
    (new_uuid(), "Ví điện tử mẫu", 0, 11),
]
G_CUSTOM = GROUPS[-1][0]

# Accounts.
A = {}


def account(key, uid, name, group, currency=CUR_MAIN, zdata="0", order=0,
            card_asset="", fin="1", pay="1", trans_expense=0, auto_pay=0,
            memo="", app=""):
    A[key] = dict(uid=uid, name=name, group=group, currency=currency,
                  zdata=zdata, order=order, card_asset=card_asset, fin=fin,
                  pay=pay, trans_expense=trans_expense, auto_pay=auto_pay,
                  memo=memo, app=app)


account("cash", "1", "Ví tiền mặt mẫu", "11", order=0)
account("bank_a", new_uuid(), "Ngân hàng Sao Biển", "1", order=0,
        memo="Tài khoản lương (dữ liệu giả)")
account("bank_b", new_uuid(), "Ngân hàng Hải Âu", "1", order=1)
account("credit", new_uuid(), "Thẻ Cầu Vồng", "2", order=0,
        card_asset=A["bank_a"]["uid"], fin="20", pay="5", auto_pay=1)
account("debit", new_uuid(), "Thẻ ghi nợ Hải Âu", "3", order=0,
        card_asset=A["bank_b"]["uid"])
account("saving", new_uuid(), "Sổ tiết kiệm 6 tháng (giả)", "4", order=0,
        trans_expense=1)
account("wallet", new_uuid(), "Ví điện tử Mây Xanh", G_CUSTOM, order=0,
        app=None)
account("usd", new_uuid(), "Tài khoản đô thử", "1", currency=CUR_USD, order=2)
account("gold", new_uuid(), "Hộp vàng giả", "8", currency=CUR_GOLD, order=0)
account("old", new_uuid(), "Tài khoản cũ đã ẩn", "1", zdata="1", order=3)
account("unused", "2", "Tài khoản chưa dùng", "6", zdata="1", order=0)
account("odd", new_uuid(), "Tài khoản lạ (ZDATA rỗng)", "1", zdata="",
        order=4, card_asset="0")

# Categories. TYPE 0 = income, 1 = expense. Built-in categories have small
# integer uids and pUid '0'; their subcategories point at them. Categories
# the user adds have UUIDs, and a top-level one has pUid ''.
CATS = []  # (uid, name, TYPE, STATUS, pUid, deleted, orderseq)


def cat(uid, name, kind, parent=None, deleted=False, builtin=False):
    status = 2 if parent else 0
    p_uid = parent if parent else ("0" if builtin else "")
    CATS.append(dict(uid=uid, name=name, type=kind, status=status, puid=p_uid,
                     deleted=deleted, order=len(CATS)))
    return uid


INC = {}
EXP = {}
INC["salary"] = cat("1", "Lương tháng (mẫu)", 0, builtin=True)
INC["bonus"] = cat("2", "Thưởng dự án mẫu", 0, builtin=True)
INC["interest"] = cat("3", "Lãi tiền gửi mẫu", 0, builtin=True)
INC["old_income"] = cat("4", "Thu nhập cũ đã xoá", 0, builtin=True, deleted=True)
INC["gift"] = cat(new_uuid(), "Quà biếu tết mẫu", 0)
INC["gift_red"] = cat(new_uuid(), "Lì xì mẫu", 0, parent=INC["gift"])
INC["gift_gold"] = cat(new_uuid(), "Vàng mừng mẫu", 0, parent=INC["gift"])
INC["side"] = cat(new_uuid(), "Bán đồ cũ mẫu", 0)
INC["unused"] = cat(new_uuid(), "Thu chưa dùng mẫu", 0)
INC["unused_sub"] = cat(new_uuid(), "Con chưa dùng mẫu", 0, parent=INC["unused"])
INC["start"] = cat(new_uuid(), "Tiền có sẵn mẫu", 0)

EXP["food"] = cat("6", "Ăn uống mẫu", 1, builtin=True)
EXP["breakfast"] = cat("18", "Bữa sáng mẫu", 1, parent="6")
EXP["market"] = cat("19", "Đi chợ mẫu", 1, parent="6")
EXP["coffee"] = cat("20", "Cà phê mẫu", 1, parent="6")
EXP["food_del"] = cat("21", "Ăn khuya đã xoá", 1, parent="6", deleted=True)
EXP["transport"] = cat("7", "Đi lại mẫu", 1, builtin=True)
EXP["fuel"] = cat("22", "Xăng xe mẫu", 1, parent="7")
EXP["parking"] = cat("23", "Gửi xe mẫu", 1, parent="7")
EXP["taxi"] = cat("24", "Xe ôm mẫu", 1, parent="7")
EXP["home"] = cat("8", "Nhà cửa mẫu", 1, builtin=True)
EXP["power"] = cat("25", "Điện mẫu", 1, parent="8")
EXP["water"] = cat("26", "Nước mẫu", 1, parent="8")
EXP["net"] = cat("27", "Mạng internet mẫu", 1, parent="8")
EXP["health"] = cat("9", "Sức khoẻ mẫu", 1, builtin=True)
EXP["drug"] = cat("28", "Thuốc mẫu", 1, parent="9")
EXP["old_hobby"] = cat("10", "Sở thích cũ đã xoá", 1, builtin=True, deleted=True)
EXP["old_hobby_sub"] = cat("29", "Con của mục đã xoá", 1, parent="10", deleted=True)
EXP["edu"] = cat("11", "Học hành mẫu", 1, builtin=True)
EXP["books"] = cat("30", "Sách vở mẫu", 1, parent="11")
EXP["fee"] = cat("12", "Phí ngân hàng mẫu", 1, builtin=True)
EXP["other"] = cat("13", "Chi khác mẫu", 1, builtin=True)
EXP["kids"] = cat(new_uuid(), "Con nhỏ mẫu", 1)
EXP["milk"] = cat(new_uuid(), "Sữa bột mẫu", 1, parent=EXP["kids"])
EXP["toys"] = cat(new_uuid(), "Đồ chơi mẫu", 1, parent=EXP["kids"])
EXP["shop"] = cat(new_uuid(), "Mua sắm mẫu", 1)
EXP["clothes"] = cat(new_uuid(), "Quần áo mẫu", 1, parent=EXP["shop"])
EXP["gadget"] = cat(new_uuid(), "Đồ điện tử mẫu", 1, parent=EXP["shop"])
EXP["party"] = cat(new_uuid(), "Hiếu hỉ mẫu", 1)
EXP["unused"] = cat(new_uuid(), "Chi chưa dùng mẫu", 1)
EXP["unused_del"] = cat(new_uuid(), "Chi đã xoá chưa dùng", 1, deleted=True)
EXP["unused_sub"] = cat(new_uuid(), "Con chưa dùng (chi)", 1, parent=EXP["unused"])

MODIFIED_BAL = "-4"  # the pseudo category of a balance adjustment

EXPENSE_CHOICES = [
    ("breakfast", 25_000, 65_000), ("market", 80_000, 650_000),
    ("coffee", 20_000, 75_000), ("fuel", 50_000, 120_000),
    ("parking", 5_000, 30_000), ("taxi", 15_000, 90_000),
    ("power", 300_000, 1_200_000), ("water", 80_000, 250_000),
    ("net", 180_000, 330_000), ("drug", 40_000, 400_000),
    ("books", 30_000, 300_000), ("milk", 250_000, 900_000),
    ("toys", 60_000, 500_000), ("clothes", 150_000, 1_500_000),
    ("gadget", 900_000, 14_000_000), ("party", 200_000, 1_000_000),
    ("food", 40_000, 300_000), ("other", 10_000, 200_000),
]
MEMOS = [
    "", "", "", "", "", "chợ sáng (giả)", "đổ xăng thử", "cafe với bạn (giả)",
    "test memo", "mua cho bé (giả)", "tiền điện tháng (giả)", "sample note",
    "quà sinh nhật (giả)", "đồ dùng nhà bếp (giả)", "grab về nhà (giả)",
    "đóng học phí (giả)", "😀 ghi chú có emoji", "👨‍👩‍👧 ghi chú ZWJ",
]

# ---------------------------------------------------------------------------
# Transactions
# ---------------------------------------------------------------------------

TX = []  # dicts with every INOUTCOME column
TX_TAG = []
aid = 0


def next_aid(gap_chance=0.04):
    """AIDs grow by one; a few gaps stand for rows Money Manager deleted."""
    global aid
    aid += 1
    if rng.random() < gap_chance:
        aid += rng.randint(1, 3)
    return aid


def round_amount(lo, hi):
    """A positive VND amount ending in a non-zero ten (e.g. 48,310)."""
    value = rng.randint(lo // 10, hi // 10) * 10
    if value % 100 == 0:
        value += 10 * rng.randint(1, 9)
    return value


def row(do_type, acc_key, when, amount, main_amount=None, ctg="", to_key=None,
        memo="", trans="", fee="", description="", is_del=0, plain_int=False):
    acc = A[acc_key]
    zdate = epoch_ms(when) if isinstance(when, dt.datetime) else when
    local = dt.datetime.fromtimestamp(zdate / 1000, LOCAL)
    main = amount if main_amount is None else main_amount
    account_text = str(int(amount)) if plain_int else java_double(amount)
    r = dict(
        AID=next_aid(), uid=new_uuid(), assetUid=acc["uid"],
        CARDDIVIDMONTH="0" if rng.random() > 0.002 else "",
        ctgUid=ctg, toAssetUid=A[to_key]["uid"] if to_key else "",
        ZCONTENT=memo, ZDATE=str(zdate), WDATE=local.strftime("%Y-%m-%d"),
        wtime=None, paid=None, DO_TYPE=str(do_type),
        ZMONEY=java_double(main), txUidTrans=trans, ZDATA=description,
        SMS_RDATE="" if rng.random() > 0.02 else None,
        IN_ZMONEY=account_text, ASSET_NIC=None, CATEGORY_NAME=None,
        cardDivideUid="" if rng.random() > 0.01 else None,
        CARD_DIVIDE_MONTH_STR="", MARK=0, txUidFee=fee,
        SMS_ORIGIN=None, SMS_PARSE_CONTENT=None, IS_DEL=is_del,
        UTIME=zdate + rng.randint(1_000, 3_600_000),
        currencyUid=acc["currency"], AMOUNT_ACCOUNT=float(amount),
        lat=None, lng=None, gstd=None, isSynced=0, syncTime=None,
        syncVersion=0,
    )
    TX.append(r)
    return r


def no_fee():
    """Income and expense rows carry NULL or '' in txUidFee, as in real files."""
    return None if rng.random() < 0.85 else ""


def no_trans():
    return "" if rng.random() > 0.01 else None


def income(acc, when, amount, ctg, memo="", **kw):
    kw.setdefault("fee", no_fee())
    kw.setdefault("trans", no_trans())
    return row(0, acc, when, amount, ctg=ctg, memo=memo, **kw)


def expense(acc, when, amount, ctg, memo="", **kw):
    kw.setdefault("fee", no_fee())
    kw.setdefault("trans", no_trans())
    return row(1, acc, when, amount, ctg=ctg, memo=memo, **kw)


def transfer(src, dst, when, amount, to_amount=None, main_amount=None,
             memo="", fee_amount=None, orphan_fee_link=False):
    """Two rows sharing txUidTrans: DO_TYPE 3 on the source (toAssetUid =
    target) and DO_TYPE 4 on the target (toAssetUid = source), same ZDATE,
    memo and ZMONEY (main-currency amount). A fee is a DO_TYPE 1 row on the
    source, 1 ms later, sharing txUidFee with both transfer rows."""
    shared = new_uuid()
    fee_link = new_uuid() if (fee_amount or orphan_fee_link) else ""
    main = amount if main_amount is None else main_amount
    out = row(3, src, when, amount, main_amount=main, to_key=dst, memo=memo,
              trans=shared, fee=fee_link)
    inn = row(4, dst, int(out["ZDATE"]),
              amount if to_amount is None else to_amount,
              main_amount=main, to_key=src, memo=memo, trans=shared,
              fee=fee_link)
    inn["UTIME"] = out["UTIME"] + rng.randint(3, 9)
    if fee_amount:
        row(1, src, int(out["ZDATE"]) + 1, fee_amount, ctg=EXP["fee"],
            memo="Phí chuyển khoản (giả)", fee=fee_link, trans="")
    return out, inn


def at(day: dt.date, hour=None, minute=None, second=None, ms=None):
    return dt.datetime(day.year, day.month, day.day,
                       rng.randint(6, 22) if hour is None else hour,
                       rng.randint(0, 59) if minute is None else minute,
                       rng.randint(0, 59) if second is None else second,
                       (rng.randint(0, 999) if ms is None else ms) * 1000)


START = dt.date(2019, 1, 1)
MONTHS = 14

# Opening amounts, recorded the way Money Manager does it: income in a
# category of the user's own, and a balance adjustment (Modified Bal.).
income("cash", at(START, 8), 2_351_730, INC["start"], "tiền có sẵn (giả)")
income("bank_a", at(START, 8), 48_621_390, INC["start"], "")
income("bank_b", at(START, 8), 12_482_710, MODIFIED_BAL, "")
income("saving", at(START, 8), 60_004_530, INC["start"], "")
income("old", at(START, 8), 1_271_490, INC["start"], "")
income("usd", at(START, 9), 350.75, INC["start"], "", main_amount=round(350.75 * 23010))
income("gold", at(START, 9), 3, INC["gift_gold"], "vàng cưới (giả)",
       main_amount=3 * 3_981_270)

for m in range(MONTHS):
    month_start = dt.date(2019 + (m // 12), (m % 12) + 1, 1)
    # salary and interest
    income("bank_a", at(month_start + dt.timedelta(days=4), 9),
           round_amount(18_000_000, 24_000_000), INC["salary"],
           "lương tháng (giả)")
    if m % 3 == 2:
        income("saving", at(month_start + dt.timedelta(days=9), 10),
               round_amount(300_000, 600_000), INC["interest"], "")
    # everyday spending
    for _ in range(rng.randint(6, 9)):
        day = month_start + dt.timedelta(days=rng.randint(0, 27))
        key, lo, hi = rng.choice(EXPENSE_CHOICES)
        acc = rng.choice(["cash", "cash", "cash", "credit", "debit", "wallet",
                          "bank_a"])
        expense(acc, at(day), round_amount(lo, hi), EXP[key], rng.choice(MEMOS))
    # monthly transfers
    transfer("bank_a", "cash", at(month_start + dt.timedelta(days=5), 18),
             round_amount(2_000_000, 5_000_000), memo="rút tiền mặt (giả)")
    transfer("bank_a", "credit", at(month_start + dt.timedelta(days=3), 20),
             round_amount(1_000_000, 4_000_000), memo="trả thẻ (giả)")
    if m % 2 == 0:
        transfer("bank_a", "wallet", at(month_start + dt.timedelta(days=12)),
                 round_amount(300_000, 900_000))
    if m % 4 == 1:
        transfer("bank_a", "saving", at(month_start + dt.timedelta(days=15)),
                 round_amount(3_000_000, 6_000_000), memo="gửi góp (giả)")

# Transfers with a fee, and one whose fee row was removed (link left behind).
transfer("bank_a", "bank_b", at(dt.date(2019, 3, 8), 11), 5_000_010,
         fee_amount=11_010, memo="chuyển liên ngân hàng (giả)")
transfer("bank_b", "wallet", at(dt.date(2019, 7, 19), 15), 700_030,
         fee_amount=3_310)
transfer("bank_a", "debit", at(dt.date(2019, 10, 2), 9), 1_500_070,
         fee_amount=5_510)
transfer("bank_a", "bank_b", at(dt.date(2019, 12, 11), 14), 2_000_090,
         orphan_fee_link=True)

# Cross-currency transfers: each row is in its own account's currency;
# ZMONEY is the main-currency amount on both rows.
transfer("bank_a", "usd", at(dt.date(2019, 5, 14), 10), 11_651_380,
         to_amount=501.37, main_amount=11_651_380)
transfer("usd", "bank_b", at(dt.date(2019, 11, 20), 16), 120.5,
         to_amount=2_798_610, main_amount=2_798_610)
transfer("bank_a", "gold", at(dt.date(2019, 9, 9), 10), 8_203_410,
         to_amount=2, main_amount=8_203_410, memo="mua vàng (giả)")
expense("usd", at(dt.date(2019, 8, 3), 21), 42.99, EXP["gadget"],
        "online order (fake)", main_amount=round(42.99 * 23180))

# Balance adjustments: Modified Bal. as income and expense, and the one
# DO_TYPE 7 row seen in a real file.
income("cash", at(dt.date(2019, 6, 30), 22), 135_070, MODIFIED_BAL, "")
expense("cash", at(dt.date(2019, 9, 30), 22), 87_530, MODIFIED_BAL, "")
row(7, "odd", at(dt.date(2019, 4, 4), 12), 3_452_130, ctg=MODIFIED_BAL,
    memo="điều chỉnh (giả)", trans="", fee=None)
expense("odd", at(dt.date(2019, 4, 20), 19), 1_151_070, EXP["other"], "")
expense("odd", at(dt.date(2019, 5, 2), 19), 2_301_060, EXP["shop"], "")

# Old account, last used early on (now hidden).
expense("old", at(dt.date(2019, 2, 2), 10), 270_090, EXP["food"], "")
transfer("old", "cash", at(dt.date(2019, 2, 3), 10), 1_001_030)

# Edge cases.
edge_day = dt.date(2019, 8, 15)
expense("cash", at(edge_day, 23, 59, 59, 999), 45_670, EXP["coffee"],
        "trước nửa đêm (giả)")
expense("cash", at(edge_day + dt.timedelta(days=1), 0, 0, 0, 0), 31_230,
        EXP["breakfast"], "đúng nửa đêm (giả)")
same = at(dt.date(2019, 9, 1), 12, 0, 0, 0)
expense("cash", same, 50_010, EXP["market"], "hai dòng giống nhau (giả)")
expense("cash", same, 50_010, EXP["market"], "hai dòng giống nhau (giả)")
expense("wallet", at(dt.date(2019, 6, 6), 13), 99_990, EXP["food_del"],
        "danh mục con đã xoá (giả)")
expense("cash", at(dt.date(2019, 7, 7), 7), 64_440, EXP["food"],
        "dòng đã xoá mềm (giả)", is_del=1)
expense("bank_b", at(dt.date(2020, 1, 23), 10), 1_234_560, EXP["party"],
        "có mô tả (giả)", description="mô tả thêm: 5,5% / năm (giả) ")
expense("cash", at(dt.date(2020, 1, 24), 10), 120_070, EXP["other"],
        "", plain_int=True)
income("bank_b", at(dt.date(2019, 2, 5), 11), 3_001_050, INC["gift_red"],
       "lì xì tết (giả)")
income("cash", at(dt.date(2019, 10, 10), 15), 450_030, INC["old_income"], "")
income("wallet", at(dt.date(2019, 11, 11), 11), 230_060, INC["side"], "")

TX.sort(key=lambda r: r["AID"])

# Tags: two tags, linked to a few transactions by TX_TAG.
TAGS = [
    dict(id=1, uid=tag_uid(), name="du lịch (giả)", orderSeq=0, isDel=0,
         utime=float(BASE_TIME + 1000), isSynced=0, syncTime=None,
         syncVersion=None),
    dict(id=2, uid=tag_uid(), name="#test", orderSeq=0, isDel=0,
         utime=float(BASE_TIME + 2000), isSynced=0, syncTime=None,
         syncVersion=None),
]
tagged = [r for r in TX if r["DO_TYPE"] in ("0", "1")][5:40:7]
for n, r in enumerate(tagged, start=1):
    TX_TAG.append(dict(id=n, uid=new_uuid(), txUid=r["uid"],
                       tagUid=TAGS[n % 2]["uid"], objName="INOUTCOME",
                       orderSeq=0, isDel=1 if n == len(tagged) else 0,
                       utime=float(int(r["UTIME"]) + 5), isSynced=0,
                       syncTime=None, syncVersion=0))

# Settings (ZETC). ZDATATYPE and dataTypeKey are Money Manager's own codes.
SETTINGS = [
    (-30009, "card_accounting_type", "0"), (-23459, "start_day", "5"),
    (-12649, "sms_show_org_on_tx", "2"), (-6179, "money_color", "1"),
    (-5457, "carry_over", "1"), (1077, "sms_search_day", "7"),
    (1078, "sms_show_noti", "1"), (7759, "", "0"),
    (10000, "use_quick_add_noti", "0"), (10002, "week_start_day", "2"),
    (10003, "main_tab_first_view", "1"), (10004, "time_display_order", "2"),
    (10006, "sms_auto_save_to_tx", "0"), (10008, "month_start_weekend_type", "1"),
    (10009, "repeat_reflect_type", "0"), (10011, "show_tx_memo_on_day_list", "1"),
    (10014, "main_tab_scroll_type", "1"), (10016, "memo_btn_on_daily", "0"),
    (19810, "use_sub_category", "1"), (23274, "use_auto_complete", "1"),
]


# ---------------------------------------------------------------------------
# Write the file
# ---------------------------------------------------------------------------


def insert(db, table, values: dict):
    cols = ", ".join(values)
    marks = ", ".join("?" for _ in values)
    db.execute(f"INSERT INTO {table} ({cols}) VALUES ({marks})",
               list(values.values()))


def build(path: pathlib.Path) -> None:
    if path.exists():
        path.unlink()
    path.parent.mkdir(parents=True, exist_ok=True)
    db = sqlite3.connect(path)
    db.execute("PRAGMA page_size = 4096")
    for ddl in SCHEMA_DDL:
        db.execute(ddl)
    db.execute(f"PRAGMA user_version = {USER_VERSION}")
    insert(db, "android_metadata", {"locale": "en"})

    for n, (uid, name, iso, rate, symbol, insert_type, position, is_main,
            decimals) in enumerate(CURRENCIES, start=1):
        insert(db, "CURRENCY", dict(
            ID=n, uid=uid, NAME=name, ISO=iso, MAIN_ISO="VND", IS_DEL=0,
            ORDER_SEQ=99 + n, RATE=rate, SYMBOL=symbol, INSERT_TYPE=insert_type,
            SYMBOL_POSITION=position, IS_MAIN_CURRENCY=is_main, IS_SHOW=1,
            MODIFY_DATE=BASE_TIME + n * 60_000, DECIMAL_POINT=decimals,
            isSynced=0, syncTime=None, syncVersion=None))

    for n, (uid, name, kind, order) in enumerate(GROUPS, start=1):
        insert(db, "ASSETGROUP", dict(
            DEVICE_ID=n, uid=uid, IS_DEL=0, USETIME=BASE_TIME + n * 1000,
            ACC_GROUP_NAME=name, TYPE=kind, ORDERSEQ=order, isSynced=0,
            syncTime=None, syncVersion=None))

    for n, acc in enumerate(A.values(), start=1):
        insert(db, "ASSETS", dict(
            ID=n, CARD_DAY_FIN=acc["fin"], CARD_DAY_PAY=acc["pay"],
            NIC_NAME=acc["name"], ORDERSEQ=acc["order"], ZDATA=acc["zdata"],
            ZDATA1=acc["memo"], ZDATA2="0",
            IS_TRANS_EXPENSE=acc["trans_expense"],
            IS_CARD_AUTO_PAY=acc["auto_pay"], APP_PACKAGE=acc["app"],
            APP_NAME=acc["app"], SMS_TEL="", SMS_STRING="",
            A_UTIME=BASE_TIME + n * 3000, CARD_USAGE_HURDLE_TYPE=1,
            CARD_USAGE_HURDLE_START_DATE=None, CARD_USAGE_HURDLE_AMOUNT=0.0,
            uid=acc["uid"], currencyUid=acc["currency"],
            cardAssetUid=acc["card_asset"], groupUid=acc["group"],
            isSynced=0, syncTime=None, syncVersion=None))

    for n, c in enumerate(CATS, start=1):
        insert(db, "ZCATEGORY", dict(
            ID=n, C_IS_DEL=1 if c["deleted"] else None,
            C_UTIME=BASE_TIME + n * 500, uid=c["uid"], NAME=c["name"],
            ORDERSEQ=c["order"], TYPE=c["type"], STATUS=c["status"],
            pUid=c["puid"], isSynced=0, syncTime=None, syncVersion=0))

    for n, (code, key, value) in enumerate(SETTINGS, start=1):
        insert(db, "ZETC", dict(
            Z_PK=n, uid=new_uuid(), E_UTIME=BASE_TIME + (n % 10) * 777,
            ZDATATYPE=code, ZDATA=value,
            ZZDATA=None if key == "main_tab_first_view" else "",
            ZZDATA1=None if key == "main_tab_first_view" else "",
            ZZDATA2=None if key == "main_tab_first_view" else "",
            dataTypeKey=key, isDel=0, isSynced=0, syncTime=None,
            syncVersion=None))

    for r in TX:
        insert(db, "INOUTCOME", r)
    for t in TAGS:
        insert(db, "TAG", t)
    for t in TX_TAG:
        insert(db, "TX_TAG", t)

    db.commit()
    db.execute("VACUUM")
    db.close()


def main() -> None:
    root = pathlib.Path(__file__).resolve().parents[2]
    out = root / "test" / "fixtures" / "money_manager" / "money_manager_backup_sample.mmbak"
    build(out)
    kinds = {}
    for r in TX:
        kinds[r["DO_TYPE"]] = kinds.get(r["DO_TYPE"], 0) + 1
    print(f"wrote {out.relative_to(root)}: {len(TX)} INOUTCOME rows "
          f"{dict(sorted(kinds.items()))}, {len(A)} accounts, "
          f"{len(GROUPS)} groups, {len(CATS)} categories, "
          f"{len(CURRENCIES)} currencies, {len(TAGS)} tags, "
          f"{len(TX_TAG)} tag links, {len(SETTINGS)} settings")


if __name__ == "__main__":
    main()
