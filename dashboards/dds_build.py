"""
DDS daily file builder
======================
Reads the daily extract view (mart.dds_daily_extract) and writes the
fixed-width text file that is submitted to IATA.

Pipeline:  extract -> transform -> split_routes -> finalize -> build_lines -> write_file

Configuration comes from environment variables, nothing is hard-coded:
    DDS_DB_USER, DDS_DB_PASSWORD, DDS_DB_HOST, DDS_DB_PORT, DDS_DB_NAME
    DDS_CARRIER_ACCOUNT  - carrier accounting code used in the header
    DDS_CARRIER_IATA     - two-character airline designator
    DDS_AIRLINE_NAME     - airline name written into every record

Usage:
    python dds_build.py --date 2026-12-10
    python dds_build.py --date 2026-12-10 --out ./out --test
    python dds_build.py --selftest
"""

import argparse
import os
import sys
from datetime import date, datetime, timedelta

import numpy as np
import pandas as pd

# ------------------------------------------------------------- settings ----
DB_USER = os.environ.get("DDS_DB_USER", "")
DB_PASSWORD = os.environ.get("DDS_DB_PASSWORD", "")
DB_HOST = os.environ.get("DDS_DB_HOST", "")
DB_PORT = os.environ.get("DDS_DB_PORT", "5432")
DB_NAME = os.environ.get("DDS_DB_NAME", "")
SOURCE_VIEW = "mart.dds_daily_extract"

CARRIER_ACCT = os.environ.get("DDS_CARRIER_ACCOUNT", "")
CARRIER_IATA = os.environ.get("DDS_CARRIER_IATA", "")
AIRLINE_NAME = os.environ.get("DDS_AIRLINE_NAME", "")

LINE_ENDING = "\r\n"

# Number of decimals per currency. Any currency that is not listed here
# gets two decimals, so a new currency never needs a code change.
CURRENCY_DECIMALS = {"JPY": 0, "KRW": 0, "VND": 0, "BHD": 3, "KWD": 3, "OMR": 3}
DEFAULT_DECIMALS = 2

# --------------------------------------------------------------- lookups ---
COUPON_STATUS = {
    "Flown/Used": "I", "Refunded": "R", "Void": "V", "Open": "I",
    "Checked-In": "I", "Exchanged/Reissued": "E", "Lifted/Boarded": "I",
    "Suspended": "I", "Airport Control": "I",
}
# Fourth digit of the ticket number -> electronic ticket indicator
ET_INDICATOR = {"1": "7", "2": "6", "3": "6", "4": "6",
                "5": "6", "6": "6", "7": "6", "9": "6"}
SALES_CHANNEL = {"Web": "WEB", "Mobile": "WEB", "Agent": "DIR",
                 "OTA": "IND", "GDS": "BAGT"}

# ---------------------------------------------------------- record layout --
# Field name -> width in characters. The order is the order in the file.
FIELD_WIDTHS = {
    "Record": 1, "agent_iata_code": 8, "flight_designator": 3, "fare": 12,
    "currency_code": 4, "Filler1": 6, "commission": 11, "sales_channel": 4,
    "document_type": 1, "Endorsement": 147, "et_id": 1,
    "Fare Calculation Mode": 1, "Filler2": 25, "Payment Type": 8,
    "YR SURCHARGE": 14, "International Sale": 4, "airlanename": 71,
    "OriginalT": 14, "Filler3": 49, "amount": 12, "pnr": 13,
    "Conjunction": 1, "PrimaryT": 14, "system_provider": 4,
    "YQ SURCHARGE": 14, "Statistical Code": 3, "Tax/fee": 9, "eticket": 14,
    "booking_date": 8, "iso_contry_final": 2, "CouponTotal": 2,
    "base_total": 12, "Tour Code": 15, "coupon_status": 1, "Fire net": 12,
    "ancillary": 12,
    "Route Type_Route1": 2, "flight_designator_c6_Route1": 3,
    "departure_date_Route1": 8, "arrival_airport_Route1": 5,
    "arrival_date_Route1": 8, "arrival_time_Route1": 5,
    "departure_time_Route1": 5, "flight_Route1": 5,
    "departure_airport_Route1": 5, "Filler4": 1, "class_Route1": 2,
    "fare_class1_Route1": 15,
    "Route Type_Route2": 2, "flight_designator_c6_Route2": 3,
    "departure_date_Route2": 8, "arrival_airport_Route2": 5,
    "arrival_date_Route2": 8, "arrival_time_Route2": 5,
    "departure_time_Route2": 5, "flight_Route2": 5,
    "departure_airport_Route2": 5, "Filler5": 1, "class_Route2": 2,
    "fare_class1_Route2": 15,
    "segment3": 64, "segment4": 64, "Filler6": 87, "Filler7": 87,
    "Filler8": 87, "Filler9": 87, "Filler10": 87,
}
RECORD_ORDER = list(FIELD_WIDTHS)
RECORD_LENGTH = sum(FIELD_WIDTHS.values())  # 1223 characters

# Fields the layout leaves empty: ("spaces" | "zeros", width)
EMPTY_FIELDS = {
    "Payment Type": ("spaces", 8), "Filler1": ("spaces", 6),
    "Filler2": ("spaces", 25), "Filler3": ("spaces", 49),
    "Filler4": ("spaces", 1), "Filler5": ("spaces", 1),
    "Fare Calculation Mode": ("spaces", 1),
    "YR SURCHARGE": ("zeros", 1), "YQ SURCHARGE": ("zeros", 1),
    "International Sale": ("spaces", 4), "Conjunction": ("spaces", 1),
    "Endorsement": ("spaces", 147), "Tour Code": ("spaces", 15),
    "PrimaryT": ("spaces", 14), "OriginalT": ("spaces", 14),
    "Fire net": ("spaces", 12),
    "segment3": ("spaces", 64), "segment4": ("spaces", 64),
    "Filler6": ("spaces", 87), "Filler7": ("spaces", 87),
    "Filler8": ("spaces", 87), "Filler9": ("spaces", 87),
    "Filler10": ("spaces", 87),
}

# Coupon-level columns of the view -> field name in the record
# (each one is written twice: once for Route1 and once for Route2)
COUPON_FIELDS = {
    "flight_designator_c6": "flight_designator_c6",
    "departure_date": "departure_date",
    "arrival_airport": "arrival_airport",
    "arrival_date": "arrival_date",
    "arrival_time": "arrival_time",
    "departure_time": "departure_time",
    "flight_route": "flight",
    "departure_airport": "departure_airport",
    "class": "class",
    "fare_class1": "fare_class1",
}


# --------------------------------------------------------------- helpers ---
def safe_str(value) -> str:
    """Turn None / NaN / NaT / float into a clean string."""
    if value is None:
        return ""
    if isinstance(value, float):
        if np.isnan(value):
            return ""
        return str(int(value)) if value.is_integer() else str(value)
    try:
        if pd.isna(value):
            return ""
    except (TypeError, ValueError):
        pass
    return str(value)


def currency_code(cur) -> str:
    """USD -> USD2, JPY -> JPY0, unknown currency -> two decimals."""
    cur = safe_str(cur).strip().upper()
    if len(cur) != 3:
        return ""
    return f"{cur}{CURRENCY_DECIMALS.get(cur, DEFAULT_DECIMALS)}"


def fmt_digits(value, width: int) -> str:
    """Whole units, zero padded: 1421.84 -> '000000001421'."""
    if pd.isna(value):
        return "0" * width
    text = str(value).replace(",", "").split(".")[0]
    try:
        number = int(text)
    except ValueError:
        number = 0
    return f"{number:0{width}d}"


# -------------------------------------------------------------- extract ----
def extract() -> pd.DataFrame:
    """Read the whole daily view from PostgreSQL."""
    from sqlalchemy import create_engine

    if not DB_PASSWORD:
        raise SystemExit("Set the DDS_DB_PASSWORD environment variable first.")
    url = (f"postgresql+psycopg2://{DB_USER}:{DB_PASSWORD}"
           f"@{DB_HOST}:{DB_PORT}/{DB_NAME}")
    with create_engine(url).connect() as conn:
        return pd.read_sql_query(f"SELECT * FROM {SOURCE_VIEW};", conn)


# ------------------------------------------------------------ transform ----
def transform(df: pd.DataFrame) -> pd.DataFrame:
    """Clean the extract and derive the fields the record needs."""
    df = df.copy()

    # Keep only agents that belong in the file
    if "check_agent" in df.columns:
        df = df[df["check_agent"] == 1].copy()

    # Agent IATA code: OTA code -> IATA code -> agent code
    empty = pd.Series("", index=df.index, dtype=object)
    df["agent_iata_code"] = (
        df.get("ota_iata", empty).replace("", pd.NA)
        .fillna(df.get("iata_code", empty).replace("", pd.NA))
        .fillna(df.get("agent_code", empty).replace("", pd.NA)))

    # Country: airport country -> transaction country -> default
    df["iso_contry_final"] = (
        df.get("iso_country1", empty).replace("", pd.NA)
        .fillna(df.get("iso_country", empty).replace("", pd.NA)))
    df["iso_contry_final"] = (df["iso_contry_final"].fillna("UZ")
                              .astype(str).replace("Unknown", "UZ"))

    # Zero-fare tickets are not reported
    df["fare"] = pd.to_numeric(df["fare"].astype(str).str.replace(",", ""),
                               errors="coerce")
    df = df[df["fare"] != 0].copy()

    df["flight_designator"] = CARRIER_ACCT
    df["flight_designator_c6"] = CARRIER_IATA
    df["document_type"] = "T"
    df["airlanename"] = AIRLINE_NAME

    # Ticket number digits 4-7 identify the ticketing system
    ticket = df["eticket"].astype(str)
    df["et_id"] = ticket.str[3:4]
    df["system_provider"] = ticket.str[3:7]

    # Dates and times
    for col in ["booking_date_utc", "departure_date_utc", "arrival_date_utc"]:
        df[col] = pd.to_datetime(df[col], errors="coerce")
    df["booking_date"] = df["booking_date_utc"].dt.strftime("%Y%m%d")
    df["departure_date"] = df["departure_date_utc"].dt.strftime("%Y%m%d")
    df["arrival_date"] = df["arrival_date_utc"].dt.strftime("%Y%m%d")
    df["departure_time"] = df["departure_date_utc"].dt.strftime("%H%M")
    df["arrival_time"] = df["arrival_date_utc"].dt.strftime("%H%M")

    # Flight number without the airline prefix: "C6351" -> "351"
    df["flight_route"] = df["flight"].astype(str).apply(
        lambda x: x[2:] if x.upper().startswith("C6") else x)

    # Money columns: numbers, absolute values, no NaN
    money = ["fare", "fee", "tax", "ancillary", "commission",
             "amount", "payment_amount"]
    for col in money:
        if col not in df.columns:
            df[col] = 0
    df[money] = (df[money].replace({",": ""}, regex=True)
                 .apply(pd.to_numeric, errors="coerce").abs().fillna(0))
    df["base_total"] = df["fare"] + df["fee"] + df["tax"]
    df["Tax/fee"] = df["fee"] + df["tax"]

    if "Statistical Code" not in df.columns:
        df["Statistical Code"] = "I"
    df["Statistical Code"] = df["Statistical Code"].fillna("I")

    return df


def split_routes(df: pd.DataFrame) -> pd.DataFrame:
    """One row per ticket, with its first two coupons as Route1 / Route2.

    Ticket-level fields are taken from the first coupon and kept as they
    are; only the coupon-level fields are spread into two columns.
    """
    df = df.copy()
    key = ["pnr", "eticket"]
    df["_seg_no"] = (df.sort_values(key + ["departure_date_utc"])
                     .groupby(key).cumcount() + 1)
    df = df[df["_seg_no"] <= 2].copy()

    coupon_cols = list(COUPON_FIELDS)
    ticket_cols = [c for c in df.columns
                   if c not in coupon_cols and c not in key and c != "_seg_no"]
    base = (df[df["_seg_no"] == 1][key + ticket_cols]
            .drop_duplicates(subset=key))

    def leg(number: int, suffix: str) -> pd.DataFrame:
        part = df[df["_seg_no"] == number][key + coupon_cols].copy()
        part = part.rename(columns={c: f"{COUPON_FIELDS[c]}_{suffix}"
                                    for c in coupon_cols})
        part[f"Route Type_{suffix}"] = "01" if number == 1 else "02"
        return part

    out = (base.merge(leg(1, "Route1"), on=key, how="left")
               .merge(leg(2, "Route2"), on=key, how="left"))
    out["CouponTotal"] = np.where(out["Route Type_Route2"].notna(), "02", "01")
    return out


def finalize(df: pd.DataFrame) -> pd.DataFrame:
    """Map codes and format every value the way the layout expects."""
    df = df.copy()

    df["currency_code"] = df["currency_code"].apply(currency_code)
    df["coupon_status"] = (df["coupon_status"]
                           .map(lambda x: COUPON_STATUS.get(x, x)).fillna("I"))
    df["et_id"] = df["et_id"].astype(str).map(ET_INDICATOR)
    df["sales_channel"] = df["sales_channel"].map(SALES_CHANNEL)

    # Booking class: keep the letter before the slash ("Y/A" -> "Y")
    for col in ["class_Route1", "class_Route2"]:
        if col in df.columns:
            df[col] = df[col].apply(safe_str).str.split("/").str[0].str.strip()

    for col in ["fare", "amount", "base_total", "ancillary"]:
        df[col] = df[col].apply(lambda v: fmt_digits(v, 12))
    df["commission"] = df["commission"].apply(lambda v: fmt_digits(v, 11))
    df["Tax/fee"] = df["Tax/fee"].apply(lambda v: fmt_digits(v, 9))

    for name, (kind, width) in EMPTY_FIELDS.items():
        df[name] = ("0" if kind == "zeros" else " ") * width

    df["Record"] = 2
    return df


def build_lines(df: pd.DataFrame) -> list:
    """Pad every field to its width and join them into one line per ticket."""
    df = df.copy()
    for col in RECORD_ORDER:
        if col not in df.columns:
            df[col] = ""
        width = FIELD_WIDTHS[col]
        df[col] = df[col].map(safe_str).str.pad(width, side="right").str[:width]

    lines = df[RECORD_ORDER].agg("".join, axis=1).tolist()
    wrong = [(i, len(line)) for i, line in enumerate(lines)
             if len(line) != RECORD_LENGTH]
    if wrong:
        raise ValueError(f"{len(wrong)} lines are not {RECORD_LENGTH} characters "
                         f"long, first: {wrong[:3]}")
    return lines


# ---------------------------------------------------------------- output ---
def write_file(lines: list, report_date: str, out_dir: str, status="PROD") -> str:
    """Write header, records and trailer. report_date is YYYYMMDD.

    The header period comes from the issue dates found in the records,
    not from the --date argument, so it always matches the content.
    """
    os.makedirs(out_dir, exist_ok=True)

    # Position of the issue date inside a record
    start = sum(FIELD_WIDTHS[c]
                for c in RECORD_ORDER[:RECORD_ORDER.index("booking_date")])
    issued = sorted({line[start:start + 8] for line in lines
                     if line[start:start + 8].strip()})
    first = issued[0] if issued else report_date
    last = issued[-1] if issued else report_date
    if first != report_date or last != report_date:
        print(f"[warn] records are dated {first}..{last}, not {report_date}; "
              f"the header follows the data")

    created = datetime.now().strftime("%Y%m%d")
    header = (f"1{first}{last} {CARRIER_ACCT}{status.ljust(4)}{created}1700"
              f"2C3112UZ0101").ljust(RECORD_LENGTH)
    trailer = f"3{len(lines) + 2:011d}".ljust(RECORD_LENGTH)  # header + trailer count

    prefix = "V2_Prod" if status == "PROD" else "Test"
    path = os.path.join(out_dir, f"{prefix}_{last}_17_00_DDS_{CARRIER_ACCT}.txt")
    with open(path, "w", newline="") as f:
        f.write(header + LINE_ENDING)
        for line in lines:
            f.write(line + LINE_ENDING)
        f.write(trailer + LINE_ENDING)
    return path


def run(df: pd.DataFrame) -> list:
    return build_lines(finalize(split_routes(transform(df))))


# ----------------------------------------------------------------- tests ---
def sample_frame() -> pd.DataFrame:
    """Four made-up coupons: one-way, return (2 coupons), JPY refund."""
    base = dict(check_agent=1, ota_iata="", iata_code="", agent_code="AAATA001",
                iso_country1="", iso_country="UZ", ancillary=0, amount=0,
                discount=0, passenger="TEST/PAX", pax_type="ADT", status="OK",
                fare_rule_name="", journey_type="OneWay", a_code="",
                first_code="", transaction_date="2026-07-24",
                arrival_date_lt="", departure_date_lt="", operation_type="",
                aircraft_type="", tail_number="")
    return pd.DataFrame([
        dict(base, pnr="OW0001", fare=250.0, fee=10.0, tax=40.0, commission=5.0,
             payment_amount=300.0, eticket="9991003244161",
             booking_date_utc="2026-07-24",
             departure_date_utc="2026-08-01 07:50",
             arrival_date_utc="2026-08-01 11:30", flight="C6351",
             segment="AAA-BBB", route="AAA-BBB", fare_class="Ooptimal",
             fare_class1="OoptimalOW", arrival_airport="BBB",
             departure_airport="AAA", currency="USD", currency_code="USD",
             coupon_status="Flown/Used", sales_channel="Web",
             **{"class": "Y/O"}),
        dict(base, pnr="RT0002", fare=400.0, fee=20.0, tax=60.0, commission=8.0,
             payment_amount=480.0, eticket="9991003244170",
             booking_date_utc="2026-07-24",
             departure_date_utc="2026-08-01 07:50",
             arrival_date_utc="2026-08-01 11:30", flight="C6351",
             segment="AAA-BBB", route="AAA-BBB-AAA", fare_class="Woptimal",
             fare_class1="WoptimalRT", arrival_airport="BBB",
             departure_airport="AAA", currency="USD", currency_code="USD",
             coupon_status="Flown/Used", sales_channel="Mobile",
             **{"class": "Y/W"}),
        dict(base, pnr="RT0002", fare=400.0, fee=20.0, tax=60.0, commission=8.0,
             payment_amount=480.0, eticket="9991003244170",
             booking_date_utc="2026-07-24",
             departure_date_utc="2026-08-05 14:00",
             arrival_date_utc="2026-08-05 18:00", flight="C6352",
             segment="BBB-AAA", route="AAA-BBB-AAA", fare_class="Woptimal",
             fare_class1="WoptimalRT", arrival_airport="AAA",
             departure_airport="BBB", currency="USD", currency_code="USD",
             coupon_status="Flown/Used", sales_channel="Mobile",
             **{"class": "Y/W"}),
        dict(base, pnr="JP0003", fare=15000.0, fee=0.0, tax=500.0,
             commission=0.0, payment_amount=15500.0, eticket="9991003244180",
             booking_date_utc="2026-07-24",
             departure_date_utc="2026-08-02 09:00",
             arrival_date_utc="2026-08-02 15:00", flight="C6700",
             segment="AAA-CCC", route="AAA-CCC", fare_class="Ebase",
             fare_class1="EbaseOW", arrival_airport="CCC",
             departure_airport="AAA", currency="JPY", currency_code="JPY",
             coupon_status="Refunded", sales_channel="OTA",
             **{"class": "Y/E"}),
    ])


def field(line: str, name: str) -> str:
    """Cut one field out of a record line."""
    start = sum(FIELD_WIDTHS[c]
                for c in RECORD_ORDER[:RECORD_ORDER.index(name)])
    return line[start:start + FIELD_WIDTHS[name]]


def selftest() -> bool:
    ok = True

    def check(name, condition):
        nonlocal ok
        print(f"  [{'OK  ' if condition else 'FAIL'}] {name}")
        ok = ok and bool(condition)

    print("Record length:")
    check(f"field widths add up to 1223 (got {RECORD_LENGTH})",
          RECORD_LENGTH == 1223)

    print("Currency decimals:")
    check("USD -> USD2", currency_code("USD") == "USD2")
    check("JPY -> JPY0", currency_code("JPY") == "JPY0")
    check("BHD -> BHD3", currency_code("BHD") == "BHD3")
    check("unknown currency -> two decimals", currency_code("XYZ") == "XYZ2")

    print("Helpers:")
    check("NaN -> empty string", safe_str(np.nan) == "")
    check("3.0 -> '3'", safe_str(3.0) == "3")
    check("1421.84 -> 000000001421", fmt_digits(1421.84, 12) == "000000001421")

    print("Full pipeline (mobile sale, return trip, JPY refund):")
    lines = run(sample_frame())
    by_pnr = {field(line, "pnr").strip(): line for line in lines}
    check("4 coupons become 3 tickets", len(lines) == 3)
    check("every record is 1223 characters",
          all(len(line) == RECORD_LENGTH for line in lines))
    check("Mobile sale is reported as WEB",
          field(by_pnr["RT0002"], "sales_channel").strip() == "WEB")
    check("return ticket has two coupons",
          field(by_pnr["RT0002"], "CouponTotal") == "02")
    check("return ticket: Route2 departs from the outbound destination",
          field(by_pnr["RT0002"], "departure_airport_Route2").strip() == "BBB")
    check("one-way ticket has one coupon",
          field(by_pnr["OW0001"], "CouponTotal") == "01")
    check("ticket-level fields survive the split (et_id 1 -> 7)",
          field(by_pnr["OW0001"], "et_id") == "7")
    check("booking class 'Y/O' -> 'Y'",
          field(by_pnr["OW0001"], "class_Route1") == "Y ")
    check("JPY -> JPY0", field(by_pnr["JP0003"], "currency_code") == "JPY0")
    check("Refunded -> R", field(by_pnr["JP0003"], "coupon_status") == "R")

    print("\nRESULT:", "ALL TESTS PASSED" if ok else "SOME TESTS FAILED")
    return ok


# ------------------------------------------------------------------ main ---
def main():
    parser = argparse.ArgumentParser(description="Build the daily DDS file.")
    parser.add_argument("--date", help="report date YYYY-MM-DD (default: yesterday)")
    parser.add_argument("--out", default="out", help="output folder")
    parser.add_argument("--test", action="store_true", help="write a TEST file")
    parser.add_argument("--selftest", action="store_true", help="run the tests")
    args = parser.parse_args()

    if args.selftest:
        sys.exit(0 if selftest() else 1)

    report = args.date or (date.today() - timedelta(days=1)).isoformat()
    report_ymd = report.replace("-", "")

    df = extract()

    # If the view holds several days, keep only the requested one
    booked = (pd.to_datetime(df["booking_date_utc"], errors="coerce")
              .dt.strftime("%Y%m%d"))
    days = sorted(booked.dropna().unique())
    if report_ymd in days:
        df = df[booked == report_ymd].copy()
    else:
        print(f"[warn] no rows for {report_ymd}; the view has {days[:5]}"
              f"{'...' if len(days) > 5 else ''}, using everything")

    lines = run(df)
    path = write_file(lines, report_ymd, args.out, "TEST" if args.test else "PROD")
    print(f"Records : {len(lines)}")
    print(f"File    : {os.path.abspath(path)}")


if __name__ == "__main__":
    main()
